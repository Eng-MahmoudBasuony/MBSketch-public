#include "mac_frame_source.hpp"
#import <AVFoundation/AVFoundation.h>
#import <CoreVideo/CoreVideo.h>
#include <cmath>
#include <opencv2/imgproc.hpp>
#include <stdexcept>
namespace video_annotation {
struct MacFrameSource::Implementation {
    AVAssetReader *reader;
    AVAssetReaderTrackOutput *output;
    CGAffineTransform orientation;
    bool cancelled = false;
    int64_t previous = INT64_MIN;
};
MacFrameSource::MacFrameSource(const std::string &path)
    : implementation_(std::make_unique<Implementation>()) {
    @autoreleasepool {
        NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:path.c_str()]];
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:url options:nil];
        AVAssetTrack *track = [[asset tracksWithMediaType:AVMediaTypeVideo] firstObject];
        if (!track)
            throw std::invalid_argument("missing_video_track");
        NSError *error = nil;
        auto &state = *implementation_;
        state.reader = [[AVAssetReader alloc] initWithAsset:asset error:&error];
        if (!state.reader)
            throw std::runtime_error("video_reader_creation_failed");
        state.output = [[AVAssetReaderTrackOutput alloc]
             initWithTrack:track
            outputSettings:@{
                (id)kCVPixelBufferPixelFormatTypeKey : @(kCVPixelFormatType_32BGRA)
            }];
        state.output.alwaysCopiesSampleData = NO;
        state.orientation = track.preferredTransform;
        if (![state.reader canAddOutput:state.output])
            throw std::runtime_error("video_reader_output_failed");
        [state.reader addOutput:state.output];
        if (![state.reader startReading])
            throw std::runtime_error("video_reader_start_failed");
    }
}
MacFrameSource::~MacFrameSource() { cancel(); }
void MacFrameSource::cancel() {
    if (!implementation_ || implementation_->cancelled)
        return;
    implementation_->cancelled = true;
    [implementation_->reader cancelReading];
    implementation_->output = nil;
    implementation_->reader = nil;
}
bool MacFrameSource::next(VideoFrame &frame) {
    @autoreleasepool {
        auto &state = *implementation_;
        if (state.cancelled)
            throw std::logic_error("reader_cancelled");
        CMSampleBufferRef sample = [state.output copyNextSampleBuffer];
        if (!sample) {
            if (state.reader.status == AVAssetReaderStatusCompleted)
                return false;
            throw std::runtime_error("video_reader_failed");
        }
        // Release even if format/orientation conversion throws.
        struct SampleOwner {
            CMSampleBufferRef sample;
            ~SampleOwner() { CFRelease(sample); }
        } sampleOwner{sample};
        // Use the edited presentation timeline, just like the source inspector
        // and AVPlayer; raw media PTS may retain B-frame encoder delay.
        const auto timestamp = CMSampleBufferGetOutputPresentationTimeStamp(sample);
        const double seconds = CMTimeGetSeconds(timestamp);
        if (!std::isfinite(seconds))
            throw std::runtime_error("invalid_frame_timestamp");
        const auto time = static_cast<int64_t>(std::llround(seconds * 1000000));
        if (time <= state.previous)
            throw std::runtime_error("non_increasing_frame_timestamp");
        state.previous = time;
        CVPixelBufferRef pixels = CMSampleBufferGetImageBuffer(sample);
        if (!pixels || CVPixelBufferGetPixelFormatType(pixels) != kCVPixelFormatType_32BGRA)
            throw std::runtime_error("invalid_pixel_format");
        if (CVPixelBufferLockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess)
            throw std::runtime_error("pixel_lock_failed");
        struct PixelLock {
            CVPixelBufferRef pixels;
            ~PixelLock() { CVPixelBufferUnlockBaseAddress(pixels, kCVPixelBufferLock_ReadOnly); }
        } pixelLock{pixels};
        const int width = static_cast<int>(CVPixelBufferGetWidth(pixels)),
                  height = static_cast<int>(CVPixelBufferGetHeight(pixels));
        cv::Mat bgra(height, width, CV_8UC4, CVPixelBufferGetBaseAddress(pixels),
                     CVPixelBufferGetBytesPerRow(pixels));
        cv::Mat bgr;
        cv::cvtColor(bgra, bgr, cv::COLOR_BGRA2BGR);
        const auto t = state.orientation;
        if (!CGAffineTransformIsIdentity(t)) {
            const auto bounds = CGRectApplyAffineTransform(CGRectMake(0, 0, width, height), t);
            if (!std::isfinite(bounds.size.width) || !std::isfinite(bounds.size.height) ||
                bounds.size.width <= 0 || bounds.size.height <= 0)
                throw std::runtime_error("invalid_video_orientation");
            cv::Mat matrix = (cv::Mat_<double>(2, 3) << t.a, t.c, t.tx - bounds.origin.x, t.b, t.d,
                              t.ty - bounds.origin.y);
            cv::warpAffine(bgr, frame.pixels, matrix,
                           {static_cast<int>(std::llround(bounds.size.width)),
                            static_cast<int>(std::llround(bounds.size.height))});
        } else {
            frame.pixels = std::move(bgr);
        }
        frame.presentationMicroseconds = time;
        return true;
    }
}
} // namespace video_annotation
