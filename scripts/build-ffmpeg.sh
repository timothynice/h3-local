#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tar -xf vendor/ffmpeg-8.0.1.tar.xz -C vendor
cd vendor/ffmpeg-8.0.1
./configure --disable-autodetect --disable-everything --disable-doc --disable-debug --disable-network --disable-ffplay --disable-ffprobe --enable-ffmpeg --enable-protocol=file --enable-demuxer=matroska --enable-decoder=vp9,opus --enable-parser=vp9,opus --enable-encoder=h264_videotoolbox,aac,mjpeg --enable-muxer=mp4,image2 --enable-filter=scale,format,aresample --enable-videotoolbox --enable-audiotoolbox --enable-swscale --enable-swresample --extra-cflags=-mmacosx-version-min=14.0 --extra-ldflags=-mmacosx-version-min=14.0
make -j8
