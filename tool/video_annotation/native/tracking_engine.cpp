#include "tracking_engine.hpp"
#include <algorithm>
#include <cmath>
#include <opencv2/calib3d.hpp>
#include <opencv2/imgproc.hpp>
#include <opencv2/video/tracking.hpp>
#include <stdexcept>

namespace video_annotation {
namespace {
void validateRegion(Region region, const cv::Size &size) {
    if (region.x < 0 || region.y < 0 || region.width < 8 || region.height < 8 ||
        static_cast<int64_t>(region.x) + region.width > size.width ||
        static_cast<int64_t>(region.y) + region.height > size.height) {
        throw std::invalid_argument("invalid_region");
    }
}
std::vector<cv::Point2f> corners(Region region) {
    return {{float(region.x), float(region.y)},
            {float(region.x + region.width), float(region.y)},
            {float(region.x + region.width), float(region.y + region.height)},
            {float(region.x), float(region.y + region.height)}};
}
float median(std::vector<float> values) {
    const auto middle = values.size() / 2;
    std::nth_element(values.begin(), values.begin() + middle, values.end());
    const float upper = values[middle];
    if (values.size() % 2)
        return upper;
    return (upper + *std::max_element(values.begin(), values.begin() + middle)) / 2;
}
} // namespace
const char *statusName(Status status) {
    switch (status) {
    case Status::valid:
        return "valid";
    case Status::lost:
        return "lost";
    case Status::outside:
        return "outside";
    case Status::cut:
        return "cut";
    }
    throw std::logic_error("invalid_status");
}
Observation TrackingEngine::initialize(const cv::Mat &frame, Region target, Region viewport) {
    validateRegion(target, frame.size());
    validateRegion(viewport, frame.size());
    if ((target.rect() & viewport.rect()) != target.rect())
        throw std::invalid_argument("target_outside_viewport");
    close();
    target_ = target;
    viewport_ = viewport;
    const int padding = std::min(target.width, target.height);
    const int left = std::max(viewport.x, target.x - padding),
              top = std::max(viewport.y, target.y - padding);
    const int right = std::min(viewport.x + viewport.width, target.x + target.width + padding);
    const int bottom = std::min(viewport.y + viewport.height, target.y + target.height + padding);
    context_ = {left, top, right - left, bottom - top};
    anchorColor_ = frame.clone();
    cv::cvtColor(frame, anchorGray_, cv::COLOR_BGR2GRAY);
    previousGray_ = anchorGray_.clone();
    viewportMask_ = cv::Mat::zeros(frame.size(), CV_8U);
    viewportMask_(viewport.rect()).setTo(255);
    cv::Mat mask = cv::Mat::zeros(frame.size(), CV_8U);
    mask(context_.rect()).setTo(255);
    cv::goodFeaturesToTrack(anchorGray_, points_, policy_.maximumPoints, .01, 5, mask);
    anchors_ = points_;
    status_ = Status::valid;
    if (points_.size() < static_cast<size_t>(policy_.minimumPoints))
        return fail();
    return {Status::valid, cv::Mat::eye(2, 3, CV_64F), 1};
}
Observation TrackingEngine::fail(Status status) {
    status_ = status;
    return {status, {}, 0};
}
Observation TrackingEngine::update(const cv::Mat &frame) {
    if (anchorGray_.empty())
        throw std::logic_error("uninitialized_tracker");
    if (status_ != Status::valid)
        return {status_, {}, 0};
    if (frame.size() != anchorGray_.size())
        return fail(Status::cut);
    cv::Mat current, difference;
    cv::cvtColor(frame, current, cv::COLOR_BGR2GRAY);
    cv::absdiff(previousGray_(viewport_.rect()), current(viewport_.rect()), difference);
    if (cv::mean(difference)[0] / 255 > policy_.cutDifference)
        return fail(Status::cut);
    const int preferred = cv::norm(velocity_) >= policy_.fastMotionPixels ? 2 : 4;
    std::vector<int> levels;
    for (int level : {preferred, 3, 2, 4})
        if (std::find(levels.begin(), levels.end(), level) == levels.end())
            levels.push_back(level);
    for (int level : levels) {
        const auto candidate = estimate(current, level);
        if (!candidate)
            continue;
        const auto result = assess(frame, candidate->matrix, candidate->confidence);
        if (result.status == Status::valid)
            return accept(current, *candidate, result);
    }
    const auto recovered = templateCandidate(frame);
    if (recovered) {
        const auto result = assess(frame, recovered->matrix, recovered->confidence);
        if (result.status == Status::valid)
            return accept(current, *recovered, result);
    }
    return fail();
}
std::optional<TrackingEngine::Candidate> TrackingEngine::estimate(const cv::Mat &current,
                                                                  int level) const {
    std::vector<cv::Point2f> next, back;
    std::vector<uchar> status, backStatus;
    std::vector<float> error;
    for (const auto point : points_)
        next.push_back(point + velocity_);
    cv::calcOpticalFlowPyrLK(previousGray_, current, points_, next, status, error, {31, 31}, level,
                             {cv::TermCriteria::COUNT | cv::TermCriteria::EPS, 30, .01},
                             cv::OPTFLOW_USE_INITIAL_FLOW);
    if (next.empty())
        return {};
    back = points_;
    cv::calcOpticalFlowPyrLK(current, previousGray_, next, back, backStatus, error, {31, 31}, level,
                             {cv::TermCriteria::COUNT | cv::TermCriteria::EPS, 30, .01},
                             cv::OPTFLOW_USE_INITIAL_FLOW);
    std::vector<cv::Point2f> anchor, tracked, previous;
    for (size_t i = 0; i < points_.size(); i++) {
        if (status[i] && backStatus[i] &&
            cv::norm(back[i] - points_[i]) <= policy_.forwardBackwardPixels) {
            anchor.push_back(anchors_[i]);
            tracked.push_back(next[i]);
            previous.push_back(points_[i]);
        }
    }
    if (tracked.size() < static_cast<size_t>(policy_.minimumPoints))
        return {};
    cv::Mat inliers;
    auto matrix =
        cv::estimateAffinePartial2D(anchor, tracked, inliers, cv::RANSAC, policy_.ransacPixels);
    if (matrix.empty() || inliers.empty())
        return {};
    const double ratio = static_cast<double>(cv::countNonZero(inliers)) / inliers.total();
    const double scale = std::hypot(matrix.at<double>(0, 0), matrix.at<double>(1, 0));
    const double step = scale / previousScale_;
    if (ratio < policy_.minimumInlierRatio || step < policy_.minimumScaleStep ||
        step > policy_.maximumScaleStep)
        return {};
    Candidate candidate{matrix, {}, {}, {}, scale, ratio};
    std::vector<float> xs, ys;
    for (size_t i = 0; i < tracked.size(); i++)
        if (inliers.at<uchar>(static_cast<int>(i))) {
            candidate.points.push_back(tracked[i]);
            candidate.anchors.push_back(anchor[i]);
            xs.push_back(tracked[i].x - previous[i].x);
            ys.push_back(tracked[i].y - previous[i].y);
        }
    candidate.velocity = {median(xs), median(ys)};
    return candidate;
}
Observation TrackingEngine::assess(const cv::Mat &frame, const cv::Mat &matrix,
                                   double confidence) const {
    if (matrix.rows != 2 || matrix.cols != 3 || !cv::checkRange(matrix))
        return {};
    std::vector<cv::Point2f> quad;
    cv::transform(corners(target_), quad, matrix);
    const auto bounds = cv::boundingRect(quad);
    if ((bounds & viewport_.rect()).empty())
        return {Status::outside, {}, 0};
    for (const Region region : {target_, context_}) {
        cv::Mat local = matrix.clone();
        for (int row = 0; row < 2; row++)
            local.at<double>(row, 2) +=
                matrix.at<double>(row, 0) * region.x + matrix.at<double>(row, 1) * region.y;
        cv::Mat color, gray, visible;
        cv::warpAffine(frame, color, local, {region.width, region.height},
                       cv::INTER_LINEAR | cv::WARP_INVERSE_MAP);
        cv::cvtColor(color, gray, cv::COLOR_BGR2GRAY);
        cv::warpAffine(viewportMask_, visible, local, {region.width, region.height},
                       cv::INTER_NEAREST | cv::WARP_INVERSE_MAP);
        if (cv::countNonZero(visible) < 64)
            return {};
        const auto anchor = anchorGray_(region.rect());
        cv::Scalar beforeMean, beforeStd, afterMean, afterStd;
        cv::meanStdDev(anchor, beforeMean, beforeStd, visible);
        cv::meanStdDev(gray, afterMean, afterStd, visible);
        if (beforeStd[0] < 2 || afterStd[0] < 2)
            return {};
        cv::Mat beforeFloat, afterFloat;
        anchor.convertTo(beforeFloat, CV_32F);
        gray.convertTo(afterFloat, CV_32F);
        const double covariance =
            cv::mean((beforeFloat - beforeMean[0]).mul(afterFloat - afterMean[0]), visible)[0];
        const double correlation = covariance / (beforeStd[0] * afterStd[0]);
        cv::Mat difference;
        cv::absdiff(anchorColor_(region.rect()), color, difference);
        const auto mean = cv::mean(difference, visible);
        const double colorDifference = (mean[0] + mean[1] + mean[2]) / (3 * 255);
        if (!std::isfinite(correlation) || correlation < policy_.minimumAppearance ||
            colorDifference > policy_.maximumColorDifference)
            return {};
        confidence = std::min(confidence, correlation);
    }
    return {Status::valid, matrix.clone(), confidence};
}
std::optional<TrackingEngine::Candidate>
TrackingEngine::templateCandidate(const cv::Mat &frame) const {
    std::vector<std::pair<double, cv::Mat>> matches;
    std::vector<double> scales{previousScale_};
    for (int i = 0; i < policy_.templateScaleCandidates; i++)
        scales.push_back(
            previousScale_ *
            (policy_.minimumScaleStep + i * (policy_.maximumScaleStep - policy_.minimumScaleStep) /
                                            (policy_.templateScaleCandidates - 1)));
    for (double scale : scales) {
        cv::Mat image;
        cv::resize(anchorColor_(context_.rect()), image, {}, scale, scale, cv::INTER_LINEAR);
        if (image.cols > viewport_.width || image.rows > viewport_.height)
            continue;
        cv::Mat scores;
        cv::matchTemplate(frame(viewport_.rect()), image, scores, cv::TM_CCOEFF_NORMED);
        double score;
        cv::Point location;
        cv::minMaxLoc(scores, nullptr, &score, nullptr, &location);
        const int radius = std::max(8, static_cast<int>(std::lround(
                                           std::min(context_.width, context_.height) * scale / 2)));
        cv::Rect suppressed(location.x - radius, location.y - radius, 2 * radius + 1,
                            2 * radius + 1);
        scores(suppressed & cv::Rect(0, 0, scores.cols, scores.rows)).setTo(-1);
        double second;
        cv::minMaxLoc(scores, nullptr, &second);
        if (score < policy_.minimumAppearance || score - second < policy_.templatePeakMargin)
            continue;
        cv::Mat matrix =
            (cv::Mat_<double>(2, 3) << scale, 0, viewport_.x + location.x - scale * context_.x, 0,
             scale, viewport_.y + location.y - scale * context_.y);
        matches.push_back({score, matrix});
    }
    std::sort(matches.begin(), matches.end(),
              [](const auto &a, const auto &b) { return a.first > b.first; });
    for (const auto &[score, matrix] : matches) {
        if (assess(frame, matrix, score).status != Status::valid)
            continue;
        Candidate candidate{
            matrix, {}, anchors_, {}, std::hypot(matrix.at<double>(0, 0), matrix.at<double>(1, 0)),
            score};
        cv::transform(anchors_, candidate.points, matrix);
        std::vector<float> xs, ys;
        for (size_t i = 0; i < points_.size(); i++) {
            xs.push_back(candidate.points[i].x - points_[i].x);
            ys.push_back(candidate.points[i].y - points_[i].y);
        }
        candidate.velocity = {median(xs), median(ys)};
        return candidate;
    }
    return {};
}
Observation TrackingEngine::accept(const cv::Mat &gray, const Candidate &candidate,
                                   const Observation &result) {
    previousGray_ = gray.clone();
    points_ = candidate.points;
    anchors_ = candidate.anchors;
    velocity_ = candidate.velocity;
    previousScale_ = candidate.scale;
    return result;
}
void TrackingEngine::close() {
    anchorColor_.release();
    anchorGray_.release();
    previousGray_.release();
    viewportMask_.release();
    points_.clear();
    anchors_.clear();
    velocity_ = {};
    previousScale_ = 1;
    status_ = Status::lost;
}
} // namespace video_annotation
