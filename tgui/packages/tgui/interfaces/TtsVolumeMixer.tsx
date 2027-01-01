import type { BooleanLike } from 'common/react';
import { useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Box, Button, Icon, Section, Stack } from 'tgui/components';
import { Window } from 'tgui/layouts';

const channels = [
  ['master', 'Master Volume', 'volume-up'],
  ['local', 'Local Speech', 'comment'],
  ['radio', 'Radio', 'headset'],
  ['announcements', 'Announcements', 'bullhorn'],
  ['hivemind', 'Hivemind', 'brain'],
] as const;

type Data = {
  levels: Record<(typeof channels)[number][0], number>;
  revision: number;
  enabled: BooleanLike;
  radio: 0 | 1 | 2;
  hive: number;
};

function VolumeSlider(props: {
  readonly label: string;
  readonly value: number;
  readonly master: boolean;
  readonly onCommit: (value: number) => void;
}) {
  const { label, value, master, onCommit } = props;
  const [draft, setDraft] = useState<number | null>(null);
  const level = draft ?? value;
  const color = master ? '#258c3a' : '#2374ab';
  const commit = () => {
    if (draft !== null && draft !== value) {
      onCommit(draft);
    }
    setDraft(null);
  };
  return (
    <Stack align="center">
      <Stack.Item grow>
        <input
          aria-label={label}
          type="range"
          min={0}
          max={100}
          step={1}
          value={level}
          style={{
            display: 'block',
            width: '100%',
            margin: 0,
            height: '1.5em',
            cursor: 'ew-resize',
            appearance: 'none',
            accentColor: 'white',
            background: `linear-gradient(to right, ${color} ${level}%, #30353b ${level}%)`,
          }}
          onPointerDown={(event) =>
            event.currentTarget.setPointerCapture(event.pointerId)
          }
          onChange={(event) => setDraft(event.currentTarget.valueAsNumber)}
          onPointerUp={commit}
          onPointerCancel={() => setDraft(null)}
          onKeyUp={commit}
          onBlur={commit}
        />
      </Stack.Item>
      <Stack.Item basis="3.5em" textAlign="right" bold>
        {level}%
      </Stack.Item>
    </Stack>
  );
}

export function TtsVolumeMixer() {
  const { act, data } = useBackend<Data>();
  const { enabled, radio, hive } = data;
  // Keep the latest local levels visible while earlier updates are in flight.
  const [pending, setPending] = useState<Pick<Data, 'levels' | 'revision'>>();
  const current = pending && pending.revision > data.revision ? pending : data;
  const { levels } = current;
  const changeLevel = (channel: keyof Data['levels'], value: number) => {
    const revision = current.revision + 1;
    setPending({ revision, levels: { ...levels, [channel]: value } });
    act('set_volume', { channel, value, revision });
  };
  const reset = () => {
    const revision = current.revision + 1;
    setPending({
      revision,
      levels: {
        master: 100,
        local: 100,
        radio: 100,
        announcements: 100,
        hivemind: 100,
      },
    });
    act('reset', { revision });
  };
  return (
    <Window width={480} height={420}>
      <Window.Content scrollable>
        <Section
          title="Volume"
          buttons={
            <Button icon="undo" onClick={reset}>
              Reset Levels
            </Button>
          }
        >
          <Stack vertical>
            {channels.map(([channel, label, icon]) => (
              <Stack.Item key={channel}>
                <Stack align="center">
                  <Stack.Item basis="11em" bold={channel === 'master'}>
                    <Icon name={icon} width="1.6em" />
                    {label}
                  </Stack.Item>
                  <Stack.Item grow>
                    <VolumeSlider
                      label={label}
                      value={levels[channel]}
                      master={channel === 'master'}
                      onCommit={(value) => changeLevel(channel, value)}
                    />
                  </Stack.Item>
                </Stack>
              </Stack.Item>
            ))}
          </Stack>
          <Box mt={1} color={!enabled || !levels.master ? 'average' : 'label'}>
            {!enabled
              ? 'TTS is disabled. Change TTS Mode in Game to hear speech.'
              : !levels.master
                ? 'Master volume is muted.'
                : 'Master volume scales all channels. Set a channel to 0% to mute it.'}
          </Box>
        </Section>
        <Section title="Who to Hear">
          <Stack vertical>
            <Stack.Item>
              <Stack align="center">
                <Stack.Item basis="11em">Radio</Stack.Item>
                <Stack.Item>
                  <Button
                    selected={radio === 1}
                    tooltip="Only radio messages shown in large text (Important or Critical)."
                    onClick={() => act('radio', { mode: 1 })}
                  >
                    Command
                  </Button>
                  <Button
                    selected={radio === 2}
                    onClick={() => act('radio', { mode: 2 })}
                  >
                    Everyone
                  </Button>
                  <Button
                    selected={radio === 0}
                    onClick={() => act('radio', { mode: 0 })}
                  >
                    Off
                  </Button>
                </Stack.Item>
              </Stack>
            </Stack.Item>
            <Stack.Item>
              <Stack align="center">
                <Stack.Item basis="11em">Hivemind</Stack.Item>
                <Stack.Item>
                  <Button.Checkbox
                    checked={!!(hive & 1)}
                    onClick={() => act('hive', { role: 'queen' })}
                  >
                    Queen
                  </Button.Checkbox>
                  <Button.Checkbox
                    checked={!!(hive & 2)}
                    onClick={() => act('hive', { role: 'leaders' })}
                  >
                    Leaders
                  </Button.Checkbox>
                  <Button
                    selected={hive === 0}
                    onClick={() => act('hive', { role: 'off' })}
                  >
                    Off
                  </Button>
                </Stack.Item>
              </Stack>
            </Stack.Item>
          </Stack>
        </Section>
      </Window.Content>
    </Window>
  );
}
