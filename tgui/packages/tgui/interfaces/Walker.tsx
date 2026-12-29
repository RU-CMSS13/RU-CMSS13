/* RUCM CHANGE
import { Fragment } from 'react';
import { Table, TableCell, TableRow } from 'tgui/components/Table';

import { useBackend } from '../backend';
import { Collapsible, NoticeBox, ProgressBar, Section } from '../components';
import { Window } from '../layouts';
*/
// RUCM START
import { useBackend } from '../backend';
import { Window } from '../layouts';
// RUCM END

interface HardpointValues {
  value_name: string;
  current_value: number;
  max_value: number;
}

interface HardpointInfo {
  // RUCM START
  zone: string;
  weapon?: string;
  // RUCM END
  name: string;
  integrity: number;
  hardpoint_data_additional: HardpointValues[];
}

interface ResistanceInfo {
  name: string;
  pct: number;
}

interface WalkerInfo {
  // RUCM START
  hull_protection: number;
  hull_integrity: number;
  lost_modules: number;
  // RUCM END
  resistance_data: ResistanceInfo[];
  integrity: number;
  hardpoint_data: HardpointInfo[];
}

/* RUCM CHANGE
export const Walker = () => {
  const { data } = useBackend<WalkerInfo>();
  const { resistance_data, integrity, hardpoint_data } = data;

  const height = 150 + hardpoint_data.length * 80;

  return (
    <Window width={500} height={height}>
      <Window.Content>
        <Section>
          {integrity >= 0 ? (
            <ProgressBar
              value={integrity / 100}
              ranges={{
                good: [0.7, Infinity],
                average: [0.2, 0.7],
                bad: [-Infinity, 0.2],
              }}
            >
              Hull integrity: {integrity}%
            </ProgressBar>
          ) : (
            <NoticeBox danger>Hull destroyed!</NoticeBox>
          )}
        </Section>
        <Section>
          <Collapsible title="Current armour resistances">
            <ResistanceView resists={resistance_data} />
          </Collapsible>
        </Section>
        <Section title="Hardpoints">
          <HardpointTable hardpoints={hardpoint_data} />
        </Section>
      </Window.Content>
    </Window>
  );
};

const ResistanceView = (props: { readonly resists: ResistanceInfo[] }) => {
  return (
    <Table>
      {props.resists.map((resistance, index) => (
        <TableCell key={index}>
          <span className="GigaSpan">
            {resistance.name}: {resistance.pct * 100}%
          </span>
        </TableCell>
      ))}
    </Table>
  );
};

const HardpointTable = (props: { readonly hardpoints: HardpointInfo[] }) => {
  return (
    <>
      {props.hardpoints.map((hardpoint) => (
        <Table key={hardpoint.name}>
          <TableRow>
            <TableCell>
              <span className="LabelSpan">{hardpoint.name}</span>
            </TableCell>
          </TableRow>
          <TableRow>
            <TableCell>
              <ProgressBar
                value={hardpoint.integrity / 100}
                width={'100%'}
                ranges={{
                  good: [0.7, Infinity],
                  average: [0.2, 0.7],
                  bad: [-Infinity, 0.2],
                }}
              >
                Integrity: {hardpoint.integrity}%
              </ProgressBar>
            </TableCell>
          </TableRow>
          <TableRow>
            {hardpoint.hardpoint_data_additional.map((value) => (
              <ProgressBar
                key={value.value_name}
                width={100 / hardpoint.hardpoint_data_additional.length + '%'}
                value={value.current_value / value.max_value}
              >
                {value.value_name}: {value.current_value} / {value.max_value}
              </ProgressBar>
            ))}
          </TableRow>
        </Table>
      ))}
    </>
  );
};
*/
// RUCM START
const tone = (value: number) =>
  value <= 25 ? 'critical' : value <= 60 ? 'warning' : 'normal';

const format = (value: number) => Math.round(value * 10) / 10;

// Sprite sheet rows follow the front view. The pilot's left is screen right.
const zones = [
  'hull',
  'leftLeg',
  'rightLeg',
  'head',
  'leftArm',
  'rightArm',
  'back',
  'core',
  'armor',
];

const weapons = [
  'redy_minigun',
  'redy_smartgun',
  'redy_shotgun8g',
  'redy_wm88',
  'redy_flamer',
  'redy_l55',
  'redy_g67',
  'redy_m2558',
];

const missileRackRow = zones.length + weapons.length * 2;

function damageColumn(value?: number) {
  if (value === null || value === undefined) return 5;
  if (value <= 0) return 4;
  if (value <= 25) return 3;
  if (value <= 60) return 2;
  return value < 100 ? 1 : 0;
}

type SchematicProps = Pick<WalkerInfo, 'integrity' | 'hardpoint_data'>;

function Schematic({ integrity, hardpoint_data }: Readonly<SchematicProps>) {
  return (
    <div className="Walker__scan" aria-hidden="true">
      {zones.map((zone, row) => {
        const part = hardpoint_data.find((item) => item.zone === zone);
        const value = zone === 'hull' ? integrity : part?.integrity;
        let sprite = row;
        const isArm = zone === 'leftArm' || zone === 'rightArm';
        const isLeg = zone === 'leftLeg' || zone === 'rightLeg';
        if ((isArm || isLeg) && (!part || part.integrity <= 0)) return null;
        if (isArm && part) {
          const weapon = weapons.indexOf(part.weapon ?? '');
          if (weapon >= 0) {
            sprite = zones.length + weapon * 2 + (zone === 'leftArm' ? 1 : 0);
          }
        }
        if (zone === 'back' && part?.weapon === 'redy_m2558') {
          sprite = missileRackRow;
        }
        return (
          <div
            key={zone}
            className="Walker__layer"
            style={{
              backgroundPosition:
                damageColumn(value) * 20 +
                '% ' +
                (sprite * 100) / missileRackRow +
                '%',
            }}
          />
        );
      })}
    </div>
  );
}

function Meter({ value }: { readonly value: number }) {
  return (
    <div className="Walker__meter">
      <div style={{ width: Math.min(100, Math.max(0, value)) + '%' }} />
    </div>
  );
}

function Module({ part }: { readonly part: HardpointInfo }) {
  return (
    <div className={'Walker__part ' + tone(part.integrity)}>
      <div className="Walker__line">
        <span>{part.name}</span>
        <b>{part.integrity <= 0 ? 'BROKEN' : format(part.integrity) + '%'}</b>
      </div>
      <Meter value={part.integrity} />
      {part.hardpoint_data_additional.map((item, index) => (
        <div
          className={item.value_name === 'Reserve (s)' ? 'critical' : 'aux'}
          key={item.value_name + index}
        >
          <div className="Walker__line">
            <span>{item.value_name}</span>
            <b>
              {format(item.current_value)} / {format(item.max_value)}
            </b>
          </div>
          {item.max_value > 0 && (
            <Meter value={(100 * item.current_value) / item.max_value} />
          )}
        </div>
      ))}
    </div>
  );
}

function conditionLabel(value: number) {
  if (value <= 0) return 'DESTROYED';
  if (value <= 25) return 'CRITICAL';
  if (value <= 60) return 'WARNING';
  return value < 100 ? 'DAMAGED' : 'STABLE';
}

export const Walker = () => {
  const { data } = useBackend<WalkerInfo>();
  const { resistance_data, integrity, hardpoint_data } = data;
  const hull = data.hull_integrity;
  const condition = Math.min(hull, integrity);
  const damaged = hardpoint_data.filter(
    (part) => part.integrity > 0 && part.integrity < 100,
  ).length;
  const broken = hardpoint_data.filter((part) => part.integrity <= 0).length;
  const losses = broken + data.lost_modules;
  const count = hardpoint_data.length;
  return (
    <Window
      title="CW13  //  Pilot diagnostics"
      width={554}
      height={count ? 374 + 46 * Math.ceil(count / 2) : 330}
    >
      <Window.Content fitted scrollable className="Walker">
        <div className="Walker__body">
          <div className="Walker__hero">
            <Schematic integrity={hull} hardpoint_data={hardpoint_data} />
            <div className={'Walker__summary ' + tone(condition)}>
              <div className="Walker__label">
                TOTAL / HULL {hull}% / DR {data.hull_protection}%
              </div>
              <div className="Walker__line">
                <strong>{Math.max(0, integrity)}%</strong>
                <b>{conditionLabel(condition)}</b>
              </div>
              <Meter value={integrity} />
              <div className="Walker__caption">
                {count} installed &nbsp; / &nbsp; {damaged} damaged &nbsp; /
                &nbsp; {losses} broken
              </div>
            </div>
          </div>
          <div className="Walker__label">Armour resistance</div>
          <div className="Walker__resists">
            {resistance_data.map(({ name, pct }) => (
              <div key={name}>
                {name}
                <b className={pct < 0 ? 'critical' : ''}>
                  {format(pct * 100)}%
                </b>
              </div>
            ))}
          </div>
          <div className="Walker__label">Hardpoints</div>
          {count ? (
            <div className="Walker__parts">
              {hardpoint_data.map((part, index) => (
                <Module key={part.name + index} part={part} />
              ))}
            </div>
          ) : (
            <div className="Walker__empty">No hardpoints installed.</div>
          )}
        </div>
      </Window.Content>
    </Window>
  );
};
// RUCM END
