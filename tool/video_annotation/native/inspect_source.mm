#import <AVFoundation/AVFoundation.h>
#import <CommonCrypto/CommonDigest.h>
#import <Foundation/Foundation.h>
#include <algorithm>
#include <cmath>
#include <csignal>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <memory>
#include <sstream>
#include <stdexcept>
#include <vector>

namespace {
volatile std::sig_atomic_t cancelled = 0;
void cancel(int) { cancelled = 1; }
int64_t microseconds(CMTime time, const char *error) {
    const double seconds = CMTimeGetSeconds(time);
    if (!std::isfinite(seconds) || std::abs(seconds) >= std::ldexp(1., 63) / 1000000.)
        throw std::runtime_error(error);
    return static_cast<int64_t>(std::llround(seconds * 1000000.));
}
std::string fingerprint(const char *path) {
    std::ifstream stream(path, std::ios::binary);
    if (!stream)
        throw std::runtime_error("source_read_failed");
    CC_SHA256_CTX context;
    CC_SHA256_Init(&context);
    char buffer[65536];
    while (!cancelled && stream) {
        stream.read(buffer, sizeof(buffer));
        CC_SHA256_Update(&context, buffer, static_cast<CC_LONG>(stream.gcount()));
    }
    if (cancelled)
        return {};
    if (!stream.eof())
        throw std::runtime_error("source_read_failed");
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256_Final(digest, &context);
    std::ostringstream hex;
    hex << std::hex << std::setfill('0');
    for (const auto byte : digest)
        hex << std::setw(2) << static_cast<int>(byte);
    return hex.str();
}
class MetadataOutput {
  public:
    explicit MetadataOutput(NSString *destination) : destination_(destination) {
        if (!destination)
            return;
        if ([[NSFileManager defaultManager] fileExistsAtPath:destination])
            throw std::runtime_error("output_exists");
        temporary_ =
            [destination stringByAppendingFormat:@".partial-%@", [[NSUUID UUID] UUIDString]];
        file_ = std::make_unique<std::ofstream>([temporary_ fileSystemRepresentation],
                                                std::ios::binary);
        if (!*file_)
            throw std::runtime_error("output_open_failed");
    }
    ~MetadataOutput() {
        if (file_)
            file_->close();
        if (temporary_)
            [[NSFileManager defaultManager] removeItemAtPath:temporary_ error:nil];
    }
    std::ostream &stream() { return file_ ? *file_ : std::cout; }
    void commit() {
        stream().flush();
        if (!stream())
            throw std::runtime_error("output_write_failed");
        if (!file_)
            return;
        file_->close();
        NSError *error = nil;
        if (![[NSFileManager defaultManager] moveItemAtPath:temporary_
                                                     toPath:destination_
                                                      error:&error])
            throw std::runtime_error("output_commit_failed");
        temporary_ = nil;
    }

  private:
    NSString *destination_;
    NSString *temporary_ = nil;
    std::unique_ptr<std::ofstream> file_;
};
struct ReaderOwner {
    AVAssetReader *reader;
    ~ReaderOwner() { [reader cancelReading]; }
};
} // namespace

// Inspect compressed sample timing without decoding every image. B-frame decode
// order is not presentation order, so the saved index is explicitly sorted.
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 2 && argc != 3)
            return 2;
        std::signal(SIGTERM, cancel);
        std::signal(SIGINT, cancel);
        try {
            MetadataOutput destination(argc == 3 ? [NSString stringWithUTF8String:argv[2]] : nil);
            auto &metadata = destination.stream();
            auto *asset = [AVURLAsset
                URLAssetWithURL:[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]]
                        options:@{
                            AVURLAssetPreferPreciseDurationAndTimingKey : @YES
                        }];
            auto *track = [[asset tracksWithMediaType:AVMediaTypeVideo] firstObject];
            if (!track)
                throw std::runtime_error("missing_video_track");
            const auto frameRect = CGRectApplyAffineTransform(
                CGRectMake(0, 0, track.naturalSize.width, track.naturalSize.height),
                track.preferredTransform);
            const auto width = static_cast<int64_t>(std::llround(std::abs(frameRect.size.width))),
                       height = static_cast<int64_t>(std::llround(std::abs(frameRect.size.height)));
            if (width <= 0 || height <= 0)
                throw std::runtime_error("invalid_video_dimensions");
            NSError *error = nil;
            ReaderOwner owner{[[AVAssetReader alloc] initWithAsset:asset error:&error]};
            if (!owner.reader)
                throw std::runtime_error("reader_creation_failed");
            auto *output = [[AVAssetReaderTrackOutput alloc] initWithTrack:track
                                                            outputSettings:nil];
            output.alwaysCopiesSampleData = NO;
            if (![owner.reader canAddOutput:output])
                throw std::runtime_error("unsupported_video_format");
            [owner.reader addOutput:output];
            if (![owner.reader startReading])
                throw std::runtime_error("reader_start_failed");
            std::vector<CMTime> preciseTimes;
            std::vector<int64_t> times;
            while (!cancelled) {
                @autoreleasepool {
                    CMSampleBufferRef sample = [output copyNextSampleBuffer];
                    if (!sample)
                        break;
                    struct SampleOwner {
                        CMSampleBufferRef sample;
                        ~SampleOwner() { CFRelease(sample); }
                    } sampleOwner{sample};
                    if (CMSampleBufferGetNumSamples(sample) == 0)
                        continue;
                    if (CMSampleBufferGetNumSamples(sample) != 1)
                        throw std::runtime_error("unsupported_batched_video_sample");
                    CFArrayRef attachments = CMSampleBufferGetSampleAttachmentsArray(sample, false);
                    if (attachments && CFArrayGetCount(attachments) > 0) {
                        auto flags =
                            static_cast<CFDictionaryRef>(CFArrayGetValueAtIndex(attachments, 0));
                        if (CFDictionaryGetValue(flags, kCMSampleAttachmentKey_DoNotDisplay) ==
                            kCFBooleanTrue)
                            continue;
                    }
                    // Stored media PTS can include encoder delay. AVFoundation's
                    // output PTS applies track edits and matches AVPlayer's clock.
                    const auto timestamp = CMSampleBufferGetOutputPresentationTimeStamp(sample);
                    if (!CMTIME_IS_NUMERIC(timestamp)) {
                        // Compressed output can include a terminal marker, with no image
                        // samples or displayed timestamp. It is not a source frame.
                        if (CMSampleBufferGetNumSamples(sample) == 0)
                            continue;
                        throw std::runtime_error("invalid_sample_presentation_time");
                    }
                    preciseTimes.push_back(timestamp);
                }
            }
            if (cancelled)
                return 130;
            if (owner.reader.status != AVAssetReaderStatusCompleted || preciseTimes.empty())
                throw std::runtime_error("incomplete_video_index");
            std::sort(preciseTimes.begin(), preciseTimes.end(),
                      [](CMTime a, CMTime b) { return CMTimeCompare(a, b) < 0; });
            for (const auto time : preciseTimes)
                times.push_back(microseconds(time, "invalid_sample_time"));
            if (std::adjacent_find(times.begin(), times.end()) != times.end())
                throw std::runtime_error("duplicate_video_pts");
            const auto origin = times.front();
            const auto duration = microseconds(asset.duration, "invalid_asset_duration") - origin;
            if (duration <= 0 || times.back() - origin >= duration)
                throw std::runtime_error("invalid_video_duration");
            const auto digest = fingerprint(argv[1]);
            if (cancelled)
                return 130;
            const bool hasAudio = [[asset tracksWithMediaType:AVMediaTypeAudio] count] > 0;
            metadata << "{\"fingerprint\":\"" << digest << "\",\"width\":" << width
                     << ",\"height\":" << height << ",\"durationUs\":" << duration
                     << ",\"originUs\":" << origin
                     << ",\"hasAudio\":" << (hasAudio ? "true" : "false") << ",\"frameTimesUs\":[";
            for (size_t i = 0; i < times.size(); i++) {
                if (i)
                    metadata << ',';
                metadata << (times[i] - origin);
            }
            metadata << "],\"frameTicks\":[";
            for (size_t i = 0; i < preciseTimes.size(); i++) {
                if (i)
                    metadata << ',';
                metadata << '[' << preciseTimes[i].value << ',' << preciseTimes[i].timescale << ']';
            }
            metadata << "]}" << std::endl;
            destination.commit();
            return 0;
        } catch (const std::exception &error) {
            std::cerr << error.what() << std::endl;
            return 1;
        }
    }
}
