///TTS preference is disbaled entirely, no sound will be played.
#define TTS_SOUND_OFF "Disabled"
///TTS preference is enabled, and will give full text-to-speech.
#define TTS_SOUND_ENABLED "Enabled"
//we don't have such settings in our filters
//#define TTS_FILTER_XENO @{"[0:a] asplit [out0][out2]; [out0] asetrate=%SAMPLE_RATE%*0.8,aresample=%SAMPLE_RATE%,atempo=1/0.8,aformat=channel_layouts=mono [p0]; [out2] asetrate=%SAMPLE_RATE%*1.2,aresample=%SAMPLE_RATE%,atempo=1/1.2,aformat=channel_layouts=mono[p2]; [p0][0][p2] amix=inputs=3"}

#define TTS_LOCAL "local"
#define TTS_RADIO "radio"
#define TTS_HIVEMIND "hivemind"
#define TTS_ANNOUNCEMENTS "announcements"

#define TTS_RADIO_OFF 0
#define TTS_RADIO_COMMAND 1
#define TTS_RADIO_ALL 2

#define TTS_HIVE_QUEEN (1<<0)
#define TTS_HIVE_LEADERS (1<<1)
#define TTS_HIVE_BOTH (TTS_HIVE_QUEEN | TTS_HIVE_LEADERS)

#define VOLUME_TTS  10
