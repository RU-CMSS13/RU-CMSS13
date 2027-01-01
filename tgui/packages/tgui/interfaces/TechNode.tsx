import type { BooleanLike } from 'common/react';
import { useBackend } from 'tgui/backend';
import { Button, LabeledList, Section, Stack } from 'tgui/components';
import { Window } from 'tgui/layouts';

type Tech = { content: string; color: string; icon: string; tooltip: string };

type Data = {
  theme: string;
  name: string;
  desc: string;
  total_points: number;
  valid_tier: BooleanLike;
  can_afford: BooleanLike;
  unlocked: BooleanLike;
  cost: number;
  stats?: Tech[];
  // RUCM START
  weed_settings?: BooleanLike;
  weed_enabled?: BooleanLike;
  weed_reduction?: number;
  weed_drain?: number;
  // RUCM END
};

export const TechNode = (props) => {
  const { act, data } = useBackend<Data>();

  const {
    total_points,
    can_afford,
    valid_tier,
    unlocked,
    theme,
    cost,
    name,
    desc,
    stats,
  } = data;

  return (
    <Window width={500} height={300} theme={theme}>
      <Window.Content>
        <Stack vertical fill>
          <Stack.Item grow>
            <Section
              title="Information"
              fill
              buttons={
                <Button backgroundColor="transparent">
                  {/* RUCM START */}
                  {'Tech points: ' + Math.round(total_points * 10) / 10}
                  {/* RUCM END */}
                </Button>
              }
            >
              <LabeledList>
                <LabeledList.Item label="Name">{name}</LabeledList.Item>
                <LabeledList.Item label="Description">{desc}</LabeledList.Item>
                <LabeledList.Item label="Cost">{cost}</LabeledList.Item>

                {/* RUCM START */}
                {!!data.weed_settings && (
                  <LabeledList.Item label="Fortifying Weeds">
                    <Button
                      selected={!!data.weed_enabled}
                      onClick={() => act('toggle_weeds')}
                    >
                      {data.weed_enabled ? 'Enabled' : 'Disabled'}
                    </Button>
                    <Button
                      disabled={!!data.weed_enabled}
                      onClick={() => act('set_weed_reduction')}
                    >
                      {data.weed_reduction}% reduction
                    </Button>
                    {' ' + data.weed_drain + ' pts/min'}
                  </LabeledList.Item>
                )}
                {/* RUCM END */}
                {!!stats && (
                  <LabeledList.Item label="Statistics">
                    {stats.map((stat, i) => (
                      <Button
                        key={i}
                        color={stat.color}
                        icon={stat.icon}
                        tooltip={stat.tooltip}
                        mr="100%"
                      >
                        {stat.content}
                      </Button>
                    ))}
                  </LabeledList.Item>
                )}
              </LabeledList>
            </Section>
          </Stack.Item>

          <Stack.Item>
            <Section>
              <Button
                color="green"
                textAlign="center"
                width="100%"
                p=".5rem"
                disabled={!can_afford || !valid_tier || unlocked ? true : false}
                tooltip={
                  unlocked
                    ? 'Already unlocked'
                    : !valid_tier
                      ? 'Tech tier not unlocked'
                      : !can_afford
                        ? 'Not enough tech points'
                        : ''
                }
                onClick={() => act('purchase')}
              >
                Purchase
              </Button>
            </Section>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};
