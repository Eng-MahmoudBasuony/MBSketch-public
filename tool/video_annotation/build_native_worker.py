"""Build a pinned Apple Silicon tracking proof without changing app assets.

Requires a local OpenCV 4.10.0 checkout. Output is a fresh private artifact, not an
application release. Shipping sandbox and preview integration are separate gates.
"""
import argparse
import hashlib
import json
from pathlib import Path
import platform
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]
OPENCV_COMMIT = '71d3237a093b60a27601c20e9ee6c3e52154e8b1'
OPENCV_OPTIONS = [
    '-DCMAKE_BUILD_TYPE=Release', '-DBUILD_SHARED_LIBS=OFF',
    '-DBUILD_LIST=core,imgproc,video,calib3d,features2d,flann',
    '-DBUILD_TESTS=OFF', '-DBUILD_PERF_TESTS=OFF', '-DBUILD_EXAMPLES=OFF',
    '-DBUILD_opencv_apps=OFF', '-DWITH_IPP=OFF', '-DWITH_OPENCL=OFF',
    '-DWITH_FFMPEG=OFF', '-DWITH_AVFOUNDATION=OFF', '-DWITH_ITT=OFF',
    # Video decoding is owned by AVFoundation; no depth-camera SDK is used.
    '-DWITH_OBSENSOR=OFF',
    '-DCMAKE_OSX_DEPLOYMENT_TARGET=12.0',
]


def run(arguments):
    subprocess.run(arguments, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--build', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--opencv-build', type=Path)
    parser.add_argument('--worker-build', type=Path)
    args = parser.parse_args()
    if platform.system() != 'Darwin' or platform.machine() != 'arm64':
        parser.error('Build on macOS Apple Silicon.')
    source, build, output = args.source.resolve(), args.build.resolve(), args.output.resolve()
    actual = subprocess.check_output(['git', '-C', str(source), 'rev-parse', 'HEAD'], text=True).strip()
    if actual != OPENCV_COMMIT:
        parser.error('Expected the pinned OpenCV 4.10.0 commit.')
    if subprocess.check_output(['git', '-C', str(source), 'status', '--porcelain'], text=True).strip():
        parser.error('Pinned OpenCV source must be unchanged.')
    if output.exists():
        parser.error('Output must be a fresh private artifact directory.')
    opencv_build = args.opencv_build or build / 'opencv-build'
    worker_build = args.worker_build or build / 'worker-build'
    run(['cmake', '-S', str(source), '-B', str(opencv_build), *OPENCV_OPTIONS])
    run(['cmake', '--build', str(opencv_build), '-j4'])
    native_source = ROOT / 'tool/video_annotation/native'
    run(['cmake', '-S', str(native_source), '-B', str(worker_build),
         f'-DOpenCV_DIR={opencv_build}', '-DCMAKE_BUILD_TYPE=Release',
         '-DCMAKE_OSX_DEPLOYMENT_TARGET=12.0'])
    run(['cmake', '--build', str(worker_build), '-j4'])
    run([str(worker_build / 'tracking-contract-test')])
    output.mkdir(parents=True, exist_ok=False)
    for name in ['video-tracking-worker', 'tracking-contract-test', 'video-source-inspector', 'video-frame-reader']:
        shutil.copy2(worker_build / name, output / name)
        run(['codesign', '--force', '--sign', '-', str(output / name)])
        run(['codesign', '--verify', '--strict', str(output / name)])
    shutil.copy2(source / 'LICENSE', output / 'OpenCV-LICENSE')
    flann = (source / 'modules/flann/include/opencv2/flann/general.h').read_text()
    (output / 'FLANN-LICENSE').write_text(flann[:flann.index('*/') + 2] + '\n')
    provenance = {
        'status': 'private proof; not sandbox or app acceptance',
        'opencvCommit': actual, 'platform': platform.platform(),
        'opencvOptions': OPENCV_OPTIONS,
        'sourceHashes': {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest()
                         for p in native_source.iterdir() if p.is_file()},
        'artifactHashes': {p.name: hashlib.sha256(p.read_bytes()).hexdigest()
                           for p in output.iterdir() if p.is_file()},
    }
    (output / 'provenance.json').write_text(json.dumps(provenance, indent=2) + '\n')


if __name__ == '__main__':
    main()
