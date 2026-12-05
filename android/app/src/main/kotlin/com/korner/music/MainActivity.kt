package com.korner.music

import com.ryanheise.audioservice.AudioServiceActivity

// AudioServiceActivity (instead of FlutterActivity) keeps playback alive in the
// background and when the screen is locked, the same way the iOS build runs
// audio in the background.
class MainActivity : AudioServiceActivity()
