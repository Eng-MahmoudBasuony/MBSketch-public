#include "tracking_engine.hpp"
#include <cmath>
#include <iostream>
#include <opencv2/imgproc.hpp>
#include <stdexcept>
using namespace video_annotation;
namespace {
void require(bool condition, const char *message) {
    if (!condition)
        throw std::runtime_error(message);
}
cv::Mat fixture() {
    cv::Mat frame(400, 640, CV_8UC3, cv::Scalar(246, 246, 246));
    cv::RNG random(42);
    for (int i = 0; i < 180; i++) {
        const int x = random.uniform(105, 395), y = random.uniform(145, 215);
        cv::circle(frame, {x, y}, 2, cv::Scalar(40, 45, 55), -1);
    }
    cv::putText(frame, "hosted v1.0.0", {110, 185}, cv::FONT_HERSHEY_SIMPLEX, .6, {5, 5, 5}, 1);
    frame(cv::Rect(0, 0, 640, 40)).setTo(cv::Scalar(25, 25, 25));
    return frame;
}
} // namespace
int main() {
    cv::setNumThreads(1);
    try {
        const Region target{100, 140, 300, 80}, viewport{40, 40, 560, 320};
        auto base = fixture();
        TrackingEngine tracker;
        require(tracker.initialize(base, target, viewport).status == Status::valid,
                "initial_identity");
        for (int i = 1; i <= 10; i++) {
            const cv::Mat truth = (cv::Mat_<double>(2, 3) << 1, 0, 2 * i, 0, 1, -3 * i);
            cv::Mat moved;
            cv::warpAffine(base, moved, truth, base.size(), cv::INTER_LINEAR, cv::BORDER_CONSTANT,
                           {246, 246, 246});
            moved(cv::Rect(0, 0, 640, 40)).setTo(cv::Scalar(25, 25, 25));
            const auto result = tracker.update(moved);
            require(result.status == Status::valid, "scroll_not_valid");
            require(cv::norm(result.transform - truth, cv::NORM_INF) < 1, "scroll_identity_error");
        }
        tracker.initialize(base, target, viewport);
        cv::Mat hidden = base.clone();
        hidden(target.rect()).setTo(cv::Scalar(246, 246, 246));
        require(tracker.update(hidden).status != Status::valid, "occlusion_kept_visible");
        require(tracker.update(base).status != Status::valid, "implicit_reacquisition");
        require(tracker.initialize(base, target, viewport).status == Status::valid,
                "explicit_reset_failed");
        auto cut = base.clone();
        cv::bitwise_not(base(viewport.rect()), cut(viewport.rect()));
        require(tracker.update(cut).status == Status::cut, "cut_not_detected");
        require(tracker.update(base).transform.empty(), "invalid_exposes_transform");
        bool invalid = false;
        try {
            tracker.initialize(base, {-1, 140, 300, 80}, viewport);
        } catch (const std::invalid_argument &) {
            invalid = true;
        }
        require(invalid, "invalid_region_accepted");
        tracker.close();
        tracker.close();
        invalid = false;
        try {
            tracker.update(base);
        } catch (const std::logic_error &) {
            invalid = true;
        }
        require(invalid, "closed_tracker_accepted");
        std::cout << "Native tracking contracts passed\n";
        return 0;
    } catch (const std::exception &error) {
        std::cerr << error.what() << "\n";
        return 1;
    }
}
