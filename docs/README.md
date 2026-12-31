# Tamanina documentation

| Document | Contents |
|---|---|
| [../README.md](../README.md) | Product overview, setup, permissions |
| [../QUICK_START.md](../QUICK_START.md) | First run |
| [../DEVELOPER_GUIDE.md](../DEVELOPER_GUIDE.md) | Project structure, adding a feature, theme, testing |
| [../PRODUCTION_RELEASE.md](../PRODUCTION_RELEASE.md) | Store metadata, signing, release builds |
| [worship.md](worship.md) | Ramadan, khatma, tafsir, streak, widgets, and where the texts come from |
| [hifz/](hifz/README.md) | Recitation test (اختبار الحفظ) |

## Recitation test (hifz)

| Document | Contents |
|---|---|
| [hifz/README.md](hifz/README.md) | What it does, limits, file map, platform and privacy setup |
| [hifz/data.md](hifz/data.md) | `hifz_words.txt`: format, how it is built, license, word audio |
| [hifz/testing.md](hifz/testing.md) | Automated tests, screenshots, manual device checklist |
| [hifz/handoff.md](hifz/handoff.md) | Current status, open work, git state |

The architecture of the feature is documented next to the code, in
[lib/features/hifz/README.md](../lib/features/hifz/README.md).

## Adhan playback

The adhan screen follows the recitation and opens the supplication when playback ends. It has
pause, 10-second steps, a seek bar, volume buttons, and a replay once the adhan has ended. Closing
the screen stops playback.

On Android the service plays scheduled adhans on the alarm stream:

- The notification has Pause/Resume and Stop, so it can be controlled from the lock screen.
- A short interruption, such as a call under a minute, pauses the adhan and then continues it.
  A longer one ends it. A pause ends by itself after 10 minutes.
- The phone's alarm volume caps how loud the adhan can be. The adhan screen, the notification
  settings and **Adhan check and test** warn below 35% and can raise it.
- Volume buttons: while the adhan screen is open, they step the adhan's own volume, and at full
  volume volume-up raises the phone's alarm volume. With the screen off or another app open, they
  change the alarm volume. With the screen off Android passes the keys only to a playing media
  session, so the service keeps one on the alarm stream (`openSession`). It also handles headset
  buttons.
- If the screen turns off during the adhan, waking the phone shows the adhan screen again.
  `MainActivity.onStop` keeps it over the lock screen while `AdhanPlaybackService.isPlaying`.
- When the alarm rings on a locked phone, the service calls
  `MainActivity.showAdhanOverLockScreen`. An app left open behind the lock screen may not be
  visible, and Android hands the launch intent only to a visible activity.
- The 10-second test in **Adhan check and test** opens the adhan screen when the app is in use, as a
  real adhan does.
- `AdhanPlaybackService.status` reports `active`, `playing` and `paused`. Only `active: false`
  means the adhan has ended.

On iOS an app that is closed cannot play the adhan itself; the notification sound can, for at most 30
seconds. `adhan_alert.caf` therefore holds the opening of the adhan with all four takbirs and fades out
at 29.5 seconds. Tapping the alert plays the full recording inside Tamanina. [Apple's notification sound documentation](https://developer.apple.com/documentation/usernotifications/unnotificationsound)

## Recitation playback

Players the user starts (recitation, hifz word clips, the adhan screen, previews) are
`AppAudioPlayer` from `lib/core/services/app_audio_player.dart`. It asks Android for audio focus but
plays even when the request is refused. Some phones refuse it to every app after a call the system
never marked as ended; with plain just_audio the first tap on play then did nothing.

The player bar in the Mushaf reader has previous/next verse, pause, speed (0.75× to 1.5×, kept
between sessions), repeat, and automatic page turning. The lock screen adds a seek bar for the
current verse. The reciter is chosen under **Reading settings** in both page layouts.

## Surfaces and color

Menus and sheets use `showAppSheet` with `AppSheetHeading`, `AppActionTile`, `AppActionGroup` and
`AppActionRow` from `lib/core/widgets/tamanina_ui.dart`. The light scheme is seeded from navy, so
every `surfaceContainer*` tone is set by hand in `app_theme.dart`; otherwise Material derives cold
greys for them.

`AppTheme.systemBars` sets the status and navigation bar colors. `app.dart` applies it to every
screen; a screen whose bottom edge has another color, such as Home or the adhan screen, wraps itself
in its own `AnnotatedRegion`.
