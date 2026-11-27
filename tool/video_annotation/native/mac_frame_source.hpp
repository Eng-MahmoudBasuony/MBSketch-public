#pragma once
#include <cstdint>
#include <memory>
#include <opencv2/core.hpp>
#include <string>
namespace video_annotation {
struct VideoFrame {
    cv::Mat pixels;
    int64_t presentationMicroseconds;
};
/// Owns the AVAssetReader and decoded sample lifetime, never a UI player.
class MacFrameSource {
  public:
    explicit MacFrameSource(const std::string &path);
    ~MacFrameSource();
    MacFrameSource(const MacFrameSource &) = delete;
    MacFrameSource &operator=(const MacFrameSource &) = delete;
    bool next(VideoFrame &frame);
    void cancel();

  private:
    struct Implementation;
    std::unique_ptr<Implementation> implementation_;
};
} // namespace video_annotation
