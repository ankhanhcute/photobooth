# Photo Booth

A macOS photo booth app written in Swift and SwiftUI. Your camera view is covered in frost and falling snow, and you play with both using your hand.

## Features
- Wipe the frost away with your fingertip
- Push the falling snow around with your finger
- Take four photos with a 3-2-1 countdown
- Decorate the photo strip with gem stickers: drag, rotate, resize, undo
- Save the finished strip as a PNG

## How it works
- **AVFoundation** runs the camera and delivers video frames
- **Vision** finds hand joints in each frame on a background queue
- **SwiftUI** draws the frost, snow, stickers, and controls
- **Core Image** makes the frost texture and converts camera frames into photos
- **AppKit** handles right-click, scroll, and pinch on the stickers

## Run it
Open `photobooth.xcodeproj` in Xcode 27 on macOS 27, press Run, and allow camera access.
