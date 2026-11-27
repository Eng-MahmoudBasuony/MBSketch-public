#include "mac_frame_source.hpp"
#include <iostream>
#include <limits>
#include <opencv2/imgproc.hpp>
#include <stdexcept>

namespace {
constexpr uint64_t maximumFrameBytes = 256ULL * 1024 * 1024;
void integer(uint64_t value, unsigned bytes) {
    for (unsigned index = 0; index < bytes; ++index)
        std::cout.put(static_cast<char>((value >> (index * 8)) & 0xff));
}
}

/// Sequential owned decoder, separate from playback and tracking. Requests are
/// absolute indexed source microseconds; stdout is a bounded binary RGBA frame.
/// The input movie is never opened for writing and no temporary output is made.
int main(int argc, char **argv) {
    if (argc != 2) {
        std::cerr << "expected_source_path\n";
        return 2;
    }
    try {
        video_annotation::MacFrameSource source(argv[1]);
        video_annotation::VideoFrame frame;
        bool hasFrame = false;
        int64_t previousRequest = std::numeric_limits<int64_t>::min();
        int64_t requested;
        while (std::cin >> requested) {
            if (requested < previousRequest)
                throw std::invalid_argument("non_monotonic_frame_request");
            previousRequest = requested;
            while (!hasFrame || frame.presentationMicroseconds < requested) {
                if (!source.next(frame))
                    throw std::runtime_error("requested_frame_missing");
                hasFrame = true;
            }
            if (frame.presentationMicroseconds != requested)
                throw std::runtime_error("requested_frame_not_indexed");
            cv::Mat rgba;
            cv::cvtColor(frame.pixels, rgba, cv::COLOR_BGR2RGBA);
            const uint64_t count = rgba.total() * rgba.elemSize();
            if (!rgba.isContinuous() || count > maximumFrameBytes)
                throw std::runtime_error("invalid_frame_payload");
            std::cout.write("FRAM", 4);
            integer(rgba.cols, 4);
            integer(rgba.rows, 4);
            integer(static_cast<uint64_t>(frame.presentationMicroseconds), 8);
            integer(count, 4);
            std::cout.write(reinterpret_cast<const char *>(rgba.data), count);
            std::cout.flush();
            if (!std::cout)
                throw std::runtime_error("frame_output_closed");
        }
        if (!std::cin.eof())
            throw std::invalid_argument("invalid_frame_request");
        return 0;
    } catch (const std::exception &error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
