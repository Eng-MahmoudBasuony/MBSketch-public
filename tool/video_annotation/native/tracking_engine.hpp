#pragma once
#include <opencv2/core.hpp>
#include <optional>
#include <string>

namespace video_annotation {
struct Region {
    int x, y, width, height;
    cv::Rect rect() const { return {x, y, width, height}; }
};
enum class Status { valid, lost, outside, cut };
struct Observation {
    Status status = Status::lost;
    cv::Mat transform;
    double confidence = 0;
};
struct TrackingPolicy {
    int minimumPoints = 12;
    int maximumPoints = 240;
    double forwardBackwardPixels = 1.5;
    double ransacPixels = 2;
    double minimumInlierRatio = .7;
    double minimumAppearance = .7;
    double maximumColorDifference = .05;
    double cutDifference = .45;
    double minimumScaleStep = .8;
    double maximumScaleStep = 1.25;
    double fastMotionPixels = 20;
    double templatePeakMargin = .03;
    int templateScaleCandidates = 10;
};

/// One analysis segment. Lost state is terminal until explicit initialize.
/// Owns bounded anchor/previous images; decoded current frames are borrowed.
class TrackingEngine {
  public:
    explicit TrackingEngine(TrackingPolicy policy = {}) : policy_(policy) {}
    Observation initialize(const cv::Mat &frame, Region target, Region viewport);
    Observation update(const cv::Mat &frame);
    void close();

  private:
    struct Candidate {
        cv::Mat matrix;
        std::vector<cv::Point2f> points, anchors;
        cv::Point2f velocity;
        double scale, confidence;
    };
    std::optional<Candidate> estimate(const cv::Mat &current, int level) const;
    std::optional<Candidate> templateCandidate(const cv::Mat &frame) const;
    Observation assess(const cv::Mat &frame, const cv::Mat &transform, double confidence) const;
    Observation accept(const cv::Mat &gray, const Candidate &candidate, const Observation &result);
    Observation fail(Status status = Status::lost);
    TrackingPolicy policy_;
    Region target_{}, viewport_{}, context_{};
    cv::Mat anchorColor_, anchorGray_, previousGray_, viewportMask_;
    std::vector<cv::Point2f> points_, anchors_;
    cv::Point2f velocity_{};
    double previousScale_ = 1;
    Status status_ = Status::lost;
};
const char *statusName(Status status);
} // namespace video_annotation
