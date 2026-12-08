# Adhan recordings: sources and credits

All bundled Adhan audio is in `android/app/src/main/res/raw/` and listed in
`res/raw/keep.xml` (resource shrinking must not strip it). Every new
recording is licensed **CC BY 3.0** (https://creativecommons.org/licenses/by/3.0/)
and was **modified**: trimmed, mixed to mono, 70 Hz high-pass, 0.4 s fade-in /
2 s fade-out, loudness-normalised (~-14 LUFS), re-encoded as MP3 (44.1 kHz).
The app also shows these credits under Settings > Adhan & prayer alerts.

| File | Voice in app | Source | Author | Licence | Excerpt used |
|---|---|---|---|---|---|
| `athan_makkah.mp3` (56 kbps, 2:59, 1.26 MB) | Makkah | [File:Maghrib_Adhan_at_the_Masjid_al_Haram,_Mecca_-_25_Feb,_2012.webm](https://commons.wikimedia.org/wiki/File:Maghrib_Adhan_at_the_Masjid_al_Haram,_Mecca_-_25_Feb,_2012.webm) (from YouTube VbQnPT6ntNg) | 3omar Faruq | CC BY 3.0 | 113.9 s – 293.5 s (Adhan onset found by loudness at ~114.3 s; crowd ambience before it removed) |
| `athan_madinah.mp3` (56 kbps, 3:06, 1.31 MB) | Madinah | [File:33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg](https://commons.wikimedia.org/wiki/File:33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg) (from freesound.org/people/ejaz215/sounds/33937) | ejaz215 | CC BY 3.0 | 0 s – 186.5 s (whole file) |
| `athan_fajr.mp3` (48 kbps, 3:51, 1.38 MB) | Fajr Adhan | [File:Eid_al-Fitr_Fajr_azan_at_Malmö_Mosque_-_19_August_2012.webm](https://commons.wikimedia.org/wiki/File:Eid_al-Fitr_Fajr_azan_at_Malm%C3%B6_Mosque_-_19_August_2012.webm) (from YouTube 0IHfm4Y82xA) | Islamic Center Malmö | CC BY 3.0 | 4.2 s – 234.8 s (leading silence and the unrelated audio after ~241 s removed) |

Existing sounds (unchanged): `athan_adhan.mp3` (Standard/default voice) and
`athan_chime.wav` (Soft chime).

Not included: an Al-Aqsa Adhan — no recording with a clean, verifiable licence
was found.

Licences were checked on the Wikimedia Commons file pages on 2026-12-08.
