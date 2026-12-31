import { capitalizeFirst } from 'common/string';
import { useMemo, useState } from 'react';
import { useBackend } from 'tgui/backend';
import {
  Box,
  Button,
  Dropdown,
  Input,
  LabeledList,
  Section,
  Stack,
  Table,
} from 'tgui/components';
import { Window } from 'tgui/layouts';

type Voice = {
  id: string;
  category: string;
  gender: string;
};

type Data = {
  voices: Voice[];
  phrases: string[];
  selected: string;
};

function voiceName(id: string) {
  return id
    .split('_')
    .map((word) => capitalizeFirst(word))
    .join(' ');
}

function toggle(values: string[], value: string) {
  return values.includes(value)
    ? values.filter((item) => item !== value)
    : [...values, value];
}

export function TtsVoiceExplorer() {
  const { act, data } = useBackend<Data>();
  const { voices, phrases, selected } = data;
  const [phrase, setPhrase] = useState(phrases[0]);
  const [search, setSearch] = useState('');
  const [hiddenGenders, setHiddenGenders] = useState<string[]>([]);
  const [hiddenCategories, setHiddenCategories] = useState<string[]>([]);

  const { categories, genders, catalog } = useMemo(() => {
    const catalog = voices.map((voice) => ({
      ...voice,
      name: voiceName(voice.id),
    }));
    return {
      categories: [...new Set(voices.map((voice) => voice.category))].sort(),
      genders: [...new Set(voices.map((voice) => voice.gender))].sort(),
      catalog: catalog.sort((a, b) => a.name.localeCompare(b.name)),
    };
  }, [voices]);

  const query = search.trim().toLowerCase().replace(/_/g, ' ');
  const filtered = catalog.filter(
    (voice) =>
      !hiddenGenders.includes(voice.gender) &&
      !hiddenCategories.includes(voice.category) &&
      voice.name.toLowerCase().includes(query),
  );

  return (
    <Window width={1000} height={685}>
      <Window.Content>
        <Stack fill>
          <Stack.Item basis="40%">
            <Stack vertical fill>
              <Stack.Item>
                <Section title="Filters">
                  <LabeledList>
                    <tbody>
                      <LabeledList.Item label="Gender">
                        {genders.map((gender) => (
                          <Button.Checkbox
                            key={gender}
                            checked={!hiddenGenders.includes(gender)}
                            onClick={() =>
                              setHiddenGenders(toggle(hiddenGenders, gender))
                            }
                          >
                            {capitalizeFirst(gender)}
                          </Button.Checkbox>
                        ))}
                      </LabeledList.Item>
                      <LabeledList.Item label="Phrase (RU)">
                        <Dropdown
                          width="100%"
                          menuWidth="100%"
                          options={phrases}
                          selected={phrase}
                          onSelected={setPhrase}
                        />
                      </LabeledList.Item>
                      <LabeledList.Item label="Search">
                        <Input
                          fluid
                          placeholder="Voice name or ID..."
                          value={search}
                          onInput={(_, value) => setSearch(value)}
                        />
                      </LabeledList.Item>
                    </tbody>
                  </LabeledList>
                </Section>
              </Stack.Item>
              <Stack.Item grow>
                <Section
                  fill
                  scrollable
                  title="Categories"
                  buttons={
                    <>
                      <Button
                        icon="times"
                        disabled={hiddenCategories.length === categories.length}
                        onClick={() => setHiddenCategories(categories)}
                      >
                        Clear All
                      </Button>
                      <Button
                        icon="check"
                        disabled={!hiddenCategories.length}
                        onClick={() => setHiddenCategories([])}
                      >
                        Select All
                      </Button>
                    </>
                  }
                >
                  {categories.map((category) => (
                    <Button.Checkbox
                      key={category}
                      mb={0.5}
                      checked={!hiddenCategories.includes(category)}
                      onClick={() =>
                        setHiddenCategories(toggle(hiddenCategories, category))
                      }
                    >
                      {category}
                    </Button.Checkbox>
                  ))}
                </Section>
              </Stack.Item>
              <Stack.Item>
                <Section title="Current Voice">
                  <Box bold mb={0.5}>
                    {voiceName(selected)}
                  </Box>
                  <Box color="label">
                    Use Save Slot in TTS Settings to keep your choice.
                  </Box>
                </Section>
              </Stack.Item>
            </Stack>
          </Stack.Item>
          <Stack.Item grow>
            <Section
              fill
              scrollable
              title={`Voices (${filtered.length}/${voices.length})`}
            >
              {!voices.length ? (
                <Box color="label">
                  No voices are available for this profile.
                </Box>
              ) : !filtered.length ? (
                <Box color="label">No voices match your filters.</Box>
              ) : (
                <Table>
                  {filtered.map(({ id, name, category }) => {
                    const active = selected === id;
                    return (
                      <Table.Row
                        key={id}
                        backgroundColor={active ? '#307d45' : undefined}
                      >
                        <Table.Cell collapsing>
                          <Button
                            color="transparent"
                            width="6em"
                            onClick={() => act('select', { id })}
                          >
                            {active ? 'Selected' : 'Select'}
                          </Button>
                          <Button
                            color="transparent"
                            icon="music"
                            tooltip={`Preview ${name}`}
                            onClick={() => act('preview', { id, phrase })}
                          />
                        </Table.Cell>
                        <Table.Cell bold>{name}</Table.Cell>
                        <Table.Cell color={active ? 'white' : 'label'}>
                          {category}
                        </Table.Cell>
                      </Table.Row>
                    );
                  })}
                </Table>
              )}
            </Section>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
}
