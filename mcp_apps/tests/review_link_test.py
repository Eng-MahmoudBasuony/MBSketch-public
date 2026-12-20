"""Preserve ordinary status calls and bind review data to a single proposal."""
from pathlib import Path
import sys
import unittest
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tool/mcp"))
from resource_registry import attach_review


class ReviewLinkTest(unittest.TestCase):
    def setUp(self):
        self.params = dict(name="get_edit_status", arguments=dict(proposalId="ftp"))
        self.status = dict(proposalId="ftp", operation="create_video", status="applied")
        self.reply = dict(structuredContent=self.status, content=[], _meta={"preserve": True})

    def test_only_matches_the_requested_video(self):
        data = dict(proposalId="ftp", reviewedFrames=21)
        call = Mock(return_value=dict(structuredContent=data))
        result = attach_review(None, self.params, self.reply, call)
        call.assert_called_once_with(None, dict(name="get_quality_report", arguments=self.params["arguments"]))
        self.assertEqual(result["_meta"], {"preserve": True, "mbsketch/review": data})
        self.assertIs(result["structuredContent"], self.status)
        self.assertEqual(self.reply["_meta"], {"preserve": True})

    def test_other_edits_do_not_request_frames(self):
        call = Mock()
        for change in [dict(status="pending"), dict(operation="trace_image"), dict(proposalId="old")]:
            reply = dict(structuredContent={**self.status, **change})
            self.assertIs(attach_review(None, self.params, reply, call), reply)
        call.assert_not_called()

    def test_failed_or_mismatched_review_leaves_status_intact(self):
        for call in [Mock(side_effect=ConnectionError()), Mock(return_value=dict(isError=True)),
                     Mock(return_value=dict(structuredContent=dict(proposalId="old")))]:
            self.assertIs(attach_review(None, self.params, self.reply, call), self.reply)


class ReviewReadTest(unittest.TestCase):
    def invoke(self, name, replies):
        from editor_transport import EditorTransport
        from unittest.mock import patch
        client = EditorTransport("codex")
        grant = object()
        arguments = {"proposalId": "ftp"}
        with patch.object(client, "_invoke_once", side_effect=replies) as attempt, patch("time.sleep"):
            result = client.invoke(grant, name, arguments)
        self.assertEqual(attempt.call_count, len(replies))
        for invocation in attempt.call_args_list:
            self.assertEqual(invocation.args, (grant, name, arguments))
        self.assertEqual(result, replies[-1])

    def test_waits_for_render_plan_only_on_busy_review_reads(self):
        busy = dict(isError=True, content=[dict(type="text", text="BUSY: retry")])
        for name in ["get_quality_report", "get_review_frames"]:
            self.invoke(name, [busy, busy, {"structuredContent": {}}])
            self.invoke(name, [busy] * 4)
            self.invoke(name, [None])
            self.invoke(name, [dict(isError=True, content=[dict(type="text", text="STALE_CONTEXT")])])
        for name in ["create_video", "apply_video_fixes", "prepare_video_fixes"]:
            self.invoke(name, [busy])
