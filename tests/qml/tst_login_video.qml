import QtQuick
import QtMultimedia
import QtTest

TestCase {
    name: "LoginVideo"
    width: 418
    height: 236
    visible: true
    when: windowShown

    VideoOutput { id: video; anchors.fill: parent }
    MediaPlayer {
        id: player
        videoOutput: video
        loops: MediaPlayer.Infinite
    }

    function test_video_decodes_and_keeps_playing_across_the_loop_data() {
        return [
            {tag: "charcoal", source: "../../settings/sddm/charcoal-city/background.mp4"},
            {tag: "nord", source: "../../settings/sddm/nord-harbor/background.mp4"}
        ]
    }
    function test_video_decodes_and_keeps_playing_across_the_loop(data) {
        player.source = data.source
        player.play()
        tryCompare(player, "playbackState", MediaPlayer.PlayingState)
        tryVerify(() => player.hasVideo && player.duration > 0)
        compare(player.error, MediaPlayer.NoError)
        player.pause()
        tryCompare(player, "playbackState", MediaPlayer.PausedState)
        player.position = player.duration - 250
        tryVerify(() => player.position >= player.duration - 500)
        player.play()
        tryVerify(() => player.position < player.duration - 1000)
        compare(player.playbackState, MediaPlayer.PlayingState)
        compare(player.error, MediaPlayer.NoError)
        player.stop()
    }
}
