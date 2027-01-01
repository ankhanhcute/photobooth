# Photo Booth

A macOS photo booth app written in Swift and SwiftUI. Your camera view is covered in frost and falling snow, and you play with both using your hand.

## Features
- Wipe the frost away with your fingertip
- Blow at the camera to freeze the screen again
- Push the falling snow around with your finger
- Take four photos with a 3-2-1 countdown
- Turn the frost and snow on or off. Your photos look the way the screen does
- Pick a frame: polka dots, stripes, gingham, matcha check, purikura doodles, film and more
- Decorate the strip with cute stickers and gems: drag, rotate, resize, undo
- Save the finished strip as a print-size PNG, 1800 pixels wide

## How it works
- **AVFoundation** runs the camera and delivers video frames
- **Vision** finds hand joints, and the shape of your lips for blowing, in the camera frames on a background queue
- **SwiftUI** draws the frost, snow, stickers, and controls
- **Core Image** makes the frost texture and converts camera frames into photos
- **AppKit** handles right-click, scroll, and pinch on the stickers

## Add your own
- **Frames:** describe a new one in `StripFrames.swift`
- **Stickers:** draw one in `Tools/make-art.mjs`, run it with Node, and list it in `CuteStickers.swift`. The script needs Playwright first: `npm install --no-save playwright && npx playwright install chromium`

## Run it
Open `photobooth.xcodeproj` in Xcode 27 on macOS 27, press Run, and allow camera access.
