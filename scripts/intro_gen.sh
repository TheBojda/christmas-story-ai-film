#!/bin/sh

ffmpeg -y \
  -loop 1 -framerate 30 -t 13 -i ../assets/intro/cs_intro.png \
  -loop 1 -framerate 30 -t 24 -i ../assets/first_part/screen_01.png \
  -loop 1 -framerate 30 -t 22 -i ../assets/first_part/screen_02.png \
  -i ../assets/intro/grand_project-carol-of-the-bells_59sec-263250.mp3 \
  -i ../assets/first_part/output-1796478245037.mp3 \
  -filter_complex "
    [0:v]scale=1920:1080,setsar=1,format=yuv420p,
      fade=t=in:st=0:d=6,
      fade=t=out:st=7:d=6[v0];

    [1:v]scale=1920:1080,setsar=1,format=yuv420p,
      fade=t=in:st=0:d=1.5,
      fade=t=out:st=22.5:d=1.5[v1];

    [2:v]scale=1920:1080,setsar=1,format=yuv420p,
      fade=t=in:st=0:d=1.5,
      fade=t=out:st=18:d=4[v2];

    [v0][v1][v2]concat=n=3:v=1:a=0[v];

    [3:a]volume='if(lt(t,6),t/6,if(lt(t,7),1,if(lt(t,13),1-0.94*(t-7)/6,0.06)))':eval=frame,
      apad,atrim=duration=59,
      afade=t=out:st=55:d=4[music];

    [4:a]volume=2.0,
      apad,atrim=duration=42,
      adelay=13000:all=1[narration];

    [music][narration]amix=inputs=2:duration=first:normalize=0,
      alimiter=limit=0.95:level=0:latency=1[a]
  " \
  -map "[v]" -map "[a]" \
  -c:v libx264 -preset medium -crf 18 \
  -c:a aac -b:a 192k -ar 48000 \
  -movflags +faststart \
  -t 59 \
  ../assets/cs_opening.mp4