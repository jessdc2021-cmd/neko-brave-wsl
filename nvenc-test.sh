#!/bin/bash
gst-launch-1.0 -e videotestsrc is-live=true num-buffers=900 \
  ! video/x-raw,format=NV12,width=3840,height=2160,framerate=60/1 \
  ! cudaupload ! cudaconvert ! 'video/x-raw(memory:CUDAMemory),format=NV12' \
  ! nvautogpuh264enc preset=p5 bitrate=40000 ! h264parse ! fakesink sync=false \
  > /tmp/nvenc.log 2>&1 &
sleep 4
nvidia-smi dmon -s u -d 1 -c 8
wait
echo '--- LOG ---'
tail -5 /tmp/nvenc.log