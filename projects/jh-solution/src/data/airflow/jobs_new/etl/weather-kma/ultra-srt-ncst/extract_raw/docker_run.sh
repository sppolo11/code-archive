#!/bin/bash

docker run --rm --network suwon-net --env-file .env weather-kma-ultra-srt-ncst-fetch:0.1

#docker run --rm --network suwon-net --env-file .env -e BASE_DATE=20260526 -e BASE_TIME=1600 weather-kma-ultra-srt-ncst-fetch:0.1
