#include "mac_frame_source.hpp"
#include "tracking_engine.hpp"
#import <Foundation/Foundation.h>
#include <chrono>
#include <cmath>
#include <csignal>
#include <fstream>
#include <iostream>
#include <stdexcept>

using namespace video_annotation;
namespace {
volatile std::sig_atomic_t cancelled = 0;
void requestCancel(int) { cancelled = 1; }

Region parseRegion(id value) {
    if (![value isKindOfClass:[NSArray class]] || [value count] != 4)
        throw std::invalid_argument("invalid_region");
    int numbers[4];
    for (int i = 0; i < 4; i++) {
        id number = value[i];
        if (![number isKindOfClass:[NSNumber class]] ||
            CFGetTypeID((__bridge CFTypeRef)number) == CFBooleanGetTypeID())
            throw std::invalid_argument("invalid_region");
        const double n = [number doubleValue];
        if (!std::isfinite(n) || std::floor(n) != n || n < 0 || n > INT_MAX)
            throw std::invalid_argument("invalid_region");
        numbers[i] = static_cast<int>(n);
    }
    return {numbers[0], numbers[1], numbers[2], numbers[3]};
}

int64_t parseTime(id value, int64_t fallback) {
    if (!value)
        return fallback;
    if (![value isKindOfClass:[NSNumber class]] ||
        CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID())
        throw std::invalid_argument("invalid_analysis_time");
    const double number = [value doubleValue];
    if (!std::isfinite(number) || number < 0 || std::floor(number) != number ||
        number >= std::ldexp(1., 63))
        throw std::invalid_argument("invalid_analysis_time");
    return [value longLongValue];
}

/// Writes incrementally and exposes a result only after a complete atomic move.
class ResultWriter {
  public:
    explicit ResultWriter(NSString *destination) : destination_(destination) {
        if ([[NSFileManager defaultManager] fileExistsAtPath:destination])
            throw std::invalid_argument("output_exists");
        temporary_ =
            [destination stringByAppendingFormat:@".partial-%@", [[NSUUID UUID] UUIDString]];
        stream_.open([temporary_ fileSystemRepresentation], std::ios::binary);
        if (!stream_)
            throw std::runtime_error("output_open_failed");
        stream_ << "{\"samples\":[";
    }
    ~ResultWriter() {
        stream_.close();
        if (!committed_)
            [[NSFileManager defaultManager] removeItemAtPath:temporary_ error:nil];
    }
    void append(const Observation &observation, int64_t timestamp, double updateMs) {
        @autoreleasepool {
            id matrix = [NSNull null];
            if (observation.status == Status::valid) {
                NSMutableArray *rows = [NSMutableArray array];
                for (int row = 0; row < 2; row++)
                    [rows addObject:@[
                        @(observation.transform.at<double>(row, 0)),
                        @(observation.transform.at<double>(row, 1)),
                        @(observation.transform.at<double>(row, 2))
                    ]];
                matrix = rows;
            }
            NSDictionary *sample = @{
                @"timeUs" : @(timestamp),
                @"status" : [NSString stringWithUTF8String:statusName(observation.status)],
                @"confidence" : @(observation.confidence),
                @"updateMs" : @(updateMs),
                @"transform" : matrix
            };
            NSData *data = [NSJSONSerialization dataWithJSONObject:sample options:0 error:nil];
            if (!data)
                throw std::runtime_error("sample_encoding_failed");
            if (count_++)
                stream_ << ",";
            stream_.write(static_cast<const char *>(data.bytes), data.length);
            if (!stream_)
                throw std::runtime_error("output_write_failed");
        }
    }
    void commit(int64_t origin) {
        stream_ << "],\"firstPresentationUs\":" << origin << ",\"frames\":" << count_ << "}";
        stream_.flush();
        if (!stream_)
            throw std::runtime_error("output_write_failed");
        stream_.close();
        NSError *error = nil;
        if (![[NSFileManager defaultManager] moveItemAtPath:temporary_
                                                     toPath:destination_
                                                      error:&error])
            throw std::runtime_error("output_commit_failed");
        committed_ = true;
    }

  private:
    NSString *destination_;
    NSString *temporary_;
    std::ofstream stream_;
    size_t count_ = 0;
    bool committed_ = false;
};
} // namespace

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 3) {
            std::cerr << "Usage: video-tracking-worker <request.json> <fresh-result.json>\n";
            return 2;
        }
        std::signal(SIGTERM, requestCancel);
        std::signal(SIGINT, requestCancel);
        cv::setNumThreads(1);
        try {
            NSData *data = [NSData dataWithContentsOfFile:[NSString stringWithUTF8String:argv[1]]];
            NSError *error = nil;
            id request =
                data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:&error] : nil;
            if (![request isKindOfClass:[NSDictionary class]] ||
                ![request[@"video"] isKindOfClass:[NSString class]])
                throw std::invalid_argument("invalid_request");
            const auto start = parseTime(request[@"startUs"], 0);
            const auto end = parseTime(request[@"endUs"], INT64_MAX);
            if (end <= start)
                throw std::invalid_argument("invalid_analysis_interval");
            const Region target = parseRegion(request[@"target"]),
                         viewport = parseRegion(request[@"viewport"]);
            MacFrameSource source([request[@"video"] fileSystemRepresentation]);
            ResultWriter writer([NSString stringWithUTF8String:argv[2]]);
            TrackingEngine tracker;
            VideoFrame frame;
            int64_t origin = 0;
            bool seenSourceFrame = false;
            size_t count = 0;
            while (!cancelled && source.next(frame)) {
                const auto started = std::chrono::steady_clock::now();
                if (!seenSourceFrame) {
                    origin = frame.presentationMicroseconds;
                    seenSourceFrame = true;
                }
                const auto time = frame.presentationMicroseconds - origin;
                if (time < start)
                    continue;
                if (time >= end)
                    break;
                const auto result = !count ? tracker.initialize(frame.pixels, target, viewport)
                                           : tracker.update(frame.pixels);
                const auto elapsed = std::chrono::duration<double, std::milli>(
                                         std::chrono::steady_clock::now() - started)
                                         .count();
                writer.append(result, frame.presentationMicroseconds - origin, elapsed);
                count++;
                if (count % 30 == 0)
                    std::cout << "{\"frames\":" << count
                              << ",\"timeUs\":" << (frame.presentationMicroseconds - origin) << "}"
                              << std::endl;
            }
            source.cancel();
            tracker.close();
            if (cancelled)
                return 130;
            if (!count)
                throw std::runtime_error("empty_video");
            writer.commit(origin);
            return 0;
        } catch (const std::exception &error) {
            std::cerr << error.what() << "\n";
            return 1;
        }
    }
}
