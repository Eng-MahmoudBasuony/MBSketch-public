# Automatic storyboard topic regression

Captured from actual model planning of 24 ordered narration clips (1,401 words,
558.229333 seconds) in an isolated read-only reproduction of the reported failure.
No source audio, transcript, credentials, project assets or user drafts are included.

The original reply uses separate Hosted repository/configuration boards without
an overview return between those parts of the same explanation. Older validation
incorrectly treated each board as a new topic and rejected the plan. The topic
mapping is explicit expected classification for this fixture, not a runtime rule
based on board names. Production receives topic keys from the structured planner.
Tests use synthetic timed words to verify unchanged complete audio/range coverage,
accept same-topic board changes, reject missing returns between different topics,
and preserve legacy plans' one-topic-per-board default.
