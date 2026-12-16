import type { BooleanLike } from 'common/react';
import { useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Button, Icon } from 'tgui/components';
import { Window } from 'tgui/layouts';

type TechStat = {
  content: string;
  color?: string;
  icon?: string;
  tooltip?: string;
};

type TechnologyMetadata = {
  id: string;
  name: string;
  desc: string;
  tier: number;
  repeatable: BooleanLike;
  transition: BooleanLike;
  stats?: TechStat[];
};

type TechnologyState = {
  cost: number;
  unlocked: BooleanLike;
  valid_tier: BooleanLike;
  can_afford: BooleanLike;
  cooldown: number;
  active_remaining: number;
  desc?: string;
  weed_settings?: BooleanLike;
  weed_enabled?: BooleanLike;
  weed_cooldown?: number;
  weed_can_enable?: BooleanLike;
  weed_reduction?: number;
  weed_drain?: number;
};

type Technology = TechnologyMetadata & TechnologyState;

type Data = {
  is_xeno: BooleanLike;
  points: number;
  total_points: number;
  current_tier: number;
  can_modify: BooleanLike;
  technologies: Technology[];
  icons: Record<string, string>;
};

const TIERS = [1, 2, 3, 4] as const;
const ROMAN_TIERS = ['0', 'I', 'II', 'III', 'IV'];
const formatPoints = (points: number) => Math.round(points * 100) / 100;

const formatDuration = (seconds: number) =>
  seconds >= 60
    ? `${Math.floor(seconds / 60)}m ${seconds % 60}s`
    : `${seconds}s`;

const getStatus = (tech: Technology) => {
  if (tech.unlocked) return 'Researched';
  if (!tech.valid_tier) return 'Locked';
  if (tech.active_remaining > 0) {
    return `Active ${formatDuration(tech.active_remaining)}`;
  }
  if (tech.cooldown > 0) return `Cooldown ${tech.cooldown}s`;
  if (!tech.can_afford) return 'Insufficient RP';
  return tech.repeatable ? 'Repeatable' : 'Available';
};

const TechIcon = (props: {
  readonly image?: string;
  readonly large?: boolean;
}) => (
  <div
    className={`RucmTechweb__sprite${props.large ? ' RucmTechweb__sprite--large' : ''}`}
  >
    {props.image ? (
      <img src={`data:image/png;base64,${props.image}`} alt="" />
    ) : (
      <Icon name="question" />
    )}
  </div>
);

const getPurchaseLabel = (
  selected: Technology,
  canModify: BooleanLike,
  isXeno: BooleanLike,
) => {
  if (selected.unlocked) return 'Research complete';
  if (!canModify) return 'View-only access';
  if (!selected.valid_tier) return 'Tier or prerequisite locked';
  if (selected.active_remaining > 0) {
    return `Active — ${formatDuration(selected.active_remaining)} remaining`;
  }
  if (selected.cooldown > 0) return `Available in ${selected.cooldown}s`;
  if (!selected.can_afford) return 'Insufficient research points';
  if (selected.transition) return `Unlock Tier ${ROMAN_TIERS[selected.tier]}`;
  return isXeno ? 'Evolve hive' : 'Authorize research';
};

const WeedSettings = (props: {
  readonly selected: Technology;
  readonly canModify: BooleanLike;
}) => {
  const { act } = useBackend<Data>();
  const { selected, canModify } = props;
  const cooldown = selected.weed_cooldown ?? 0;

  return (
    <div className="RucmTechweb__settings">
      <div className="RucmTechweb__eyebrow">FORTIFYING WEEDS</div>
      <Button
        fluid
        selected={!!selected.weed_enabled}
        disabled={
          !canModify ||
          (!selected.weed_enabled &&
            (cooldown > 0 || !selected.weed_can_enable))
        }
        onClick={() => act('toggle_weeds', { id: selected.id })}
      >
        {selected.weed_enabled
          ? 'Enabled — disable'
          : cooldown > 0
            ? `Enable in ${formatDuration(cooldown)}`
            : !selected.weed_can_enable
              ? 'Insufficient research points'
              : 'Disabled — enable'}
      </Button>
      <Button
        fluid
        disabled={!canModify || !!selected.weed_enabled}
        onClick={() => act('set_weed_reduction', { id: selected.id })}
      >
        {selected.weed_reduction}% damage reduction
      </Button>
      <div className="RucmTechweb__muted">
        Drain: {selected.weed_drain} RP/min
      </div>
    </div>
  );
};

const TechnologyDetail = (props: {
  readonly selected?: Technology;
  readonly image?: string;
  readonly canModify: BooleanLike;
  readonly isXeno: BooleanLike;
}) => {
  const { act } = useBackend<Data>();
  const { selected, image, canModify, isXeno } = props;

  if (!selected) {
    return (
      <aside className="RucmTechweb__detail">
        <div className="RucmTechweb__empty">
          Select a technology to inspect it.
        </div>
      </aside>
    );
  }

  const purchaseDisabled =
    !canModify ||
    !!selected.unlocked ||
    !selected.valid_tier ||
    !selected.can_afford ||
    selected.cooldown > 0 ||
    selected.active_remaining > 0;

  return (
    <aside className="RucmTechweb__detail">
      <div className="RucmTechweb__detailHeader">
        <div className="RucmTechweb__eyebrow">
          TIER {ROMAN_TIERS[selected.tier]} ·{' '}
          {selected.transition
            ? 'PROGRESSION'
            : selected.repeatable
              ? 'REPEATABLE'
              : 'RESEARCH'}
        </div>
        <TechIcon image={image} large />
        <div className="RucmTechweb__detailName">{selected.name}</div>
        <div className="RucmTechweb__muted">{getStatus(selected)}</div>
      </div>
      <div className="RucmTechweb__detailScroll">
        <p>{selected.desc}</p>
        {selected.stats?.map((stat, index) => (
          <div className="RucmTechweb__stat" title={stat.tooltip} key={index}>
            <Icon name={stat.icon || 'plus'} /> <span>{stat.content}</span>
          </div>
        ))}
        {!!selected.weed_settings && (
          <WeedSettings selected={selected} canModify={canModify} />
        )}
      </div>
      <div className="RucmTechweb__purchase">
        <div className="RucmTechweb__costRow">
          <span>RESEARCH COST</span>
          <strong>{selected.cost} RP</strong>
        </div>
        <Button.Confirm
          key={`${selected.id}-${selected.cost}`}
          fluid
          disabled={purchaseDisabled}
          color="good"
          icon={selected.unlocked ? 'check' : 'lock-open'}
          confirmContent={`Confirm ${selected.cost} RP`}
          confirmColor="orange"
          onClick={() =>
            act('purchase', { id: selected.id, cost: selected.cost })
          }
        >
          {getPurchaseLabel(selected, canModify, isXeno)}
        </Button.Confirm>
        <div className="RucmTechweb__muted">
          {isXeno
            ? 'Requires the reigning Queen.'
            : 'Requires authorized intelligence personnel.'}
        </div>
      </div>
    </aside>
  );
};

export const Techweb = () => {
  const { data } = useBackend<Data>();
  const {
    is_xeno,
    points = 0,
    total_points = 0,
    current_tier = 0,
    can_modify,
    technologies = [],
    icons = {},
  } = data;
  const [tier, setTier] = useState(Math.max(1, current_tier));
  const [selectedId, setSelectedId] = useState<string | null>(null);

  const nodes = technologies.filter(
    (tech) => tech.tier === tier && !tech.transition,
  );
  const tierUnlock = technologies.find(
    (tech) => tech.transition && tech.tier === tier && !tech.unlocked,
  );
  const nextUnlock = technologies.find(
    (tech) => tech.transition && tech.tier === tier + 1 && !tech.unlocked,
  );
  const unlock = tier > current_tier ? tierUnlock : nextUnlock;
  const selected =
    [...nodes, ...(unlock ? [unlock] : [])].find(
      (tech) => tech.id === selectedId,
    ) ||
    (tier > current_tier ? tierUnlock : undefined) ||
    nodes[0] ||
    unlock;
  const researched = nodes.filter((tech) => tech.unlocked).length;

  return (
    <Window width={820} height={660} theme={is_xeno ? 'hive_status' : 'usmc'}>
      <Window.Content>
        <div className={`RucmTechweb${is_xeno ? ' RucmTechweb--xeno' : ''}`}>
          <header className="RucmTechweb__header">
            <div>
              <div className="RucmTechweb__eyebrow">
                <Icon name={is_xeno ? 'biohazard' : 'shield-alt'} />{' '}
                {is_xeno
                  ? 'XX-121 / HIVE CONSCIOUSNESS'
                  : 'UNITED STATES COLONIAL MARINES'}
              </div>
              <div className="RucmTechweb__title">
                {is_xeno ? 'HIVE EVOLUTION' : 'RESEARCH & DEVELOPMENT'}
              </div>
              <div className="RucmTechweb__muted">
                {is_xeno
                  ? 'HIVE / BIOLOGICAL ADAPTATION'
                  : 'ALMAYER / TECHNOLOGY CONTROL'}
              </div>
            </div>
            <div className="RucmTechweb__balance">
              <div className="RucmTechweb__eyebrow">TECH POINTS</div>
              <strong>{formatPoints(points)}</strong>
              <div className="RucmTechweb__muted">
                {formatPoints(total_points)} earned
              </div>
            </div>
          </header>
          <nav className="RucmTechweb__tiers" aria-label="Technology tiers">
            {TIERS.map((level) => (
              <button
                key={level}
                type="button"
                className={`RucmTechweb__tier${tier === level ? ' RucmTechweb__tier--selected' : ''}`}
                aria-pressed={tier === level}
                onClick={() => {
                  setTier(level);
                  setSelectedId(null);
                }}
              >
                <strong>TIER {ROMAN_TIERS[level]}</strong>
                <span>
                  <Icon
                    name={level <= current_tier ? 'check-circle' : 'lock'}
                  />{' '}
                  {level <= current_tier ? 'AVAILABLE' : 'LOCKED'}
                </span>
              </button>
            ))}
          </nav>
          <main className="RucmTechweb__main">
            <div className="RucmTechweb__catalog">
              <div className="RucmTechweb__sectionTitle">
                <span>TECHNOLOGY NODES</span>
                <span>
                  {researched} / {nodes.length} RESEARCHED
                </span>
              </div>
              <div className="RucmTechweb__catalogScroll">
                {unlock && (
                  <button
                    type="button"
                    className={`RucmTechweb__unlock${selected?.id === unlock.id ? ' RucmTechweb__unlock--selected' : ''}`}
                    onClick={() => setSelectedId(unlock.id)}
                  >
                    <Icon name="level-up-alt" /> UNLOCK TIER{' '}
                    {ROMAN_TIERS[unlock.tier]} <span>{unlock.cost} RP</span>
                  </button>
                )}
                <div className="RucmTechweb__nodes">
                  {nodes.map((tech) => (
                    <button
                      key={tech.id}
                      type="button"
                      aria-pressed={selected?.id === tech.id}
                      className={`RucmTechweb__node${selected?.id === tech.id ? ' RucmTechweb__node--selected' : ''}${!tech.valid_tier ? ' RucmTechweb__node--locked' : ''}`}
                      onClick={() => setSelectedId(tech.id)}
                    >
                      <div className="RucmTechweb__nodeTop">
                        <TechIcon image={icons[tech.id]} />
                        <span className="RucmTechweb__nodeStatus">
                          <Icon
                            name={
                              tech.unlocked
                                ? 'check'
                                : !tech.valid_tier
                                  ? 'lock'
                                  : tech.repeatable
                                    ? 'sync-alt'
                                    : 'circle'
                            }
                          />{' '}
                          {getStatus(tech)}
                        </span>
                      </div>
                      <strong>{tech.name}</strong>
                      <div className="RucmTechweb__nodeCost">
                        {tech.unlocked ? 'RESEARCHED' : `◆ ${tech.cost} RP`}
                      </div>
                    </button>
                  ))}
                </div>
                {!nodes.length && (
                  <div className="RucmTechweb__empty">
                    No technologies in this tier.
                  </div>
                )}
              </div>
            </div>
            <TechnologyDetail
              selected={selected}
              image={selected ? icons[selected.id] : undefined}
              canModify={can_modify}
              isXeno={is_xeno}
            />
          </main>
          <footer className="RucmTechweb__footer">
            <span>
              <Icon name={can_modify ? 'check-circle' : 'eye'} />{' '}
              {can_modify ? 'AUTHORIZED ACCESS' : 'VIEW-ONLY ACCESS'}
            </span>
            <span>
              {is_xeno ? 'HIVE TIER' : 'DEFCON'}{' '}
              {ROMAN_TIERS[current_tier] || current_tier} ·{' '}
              {is_xeno ? 'HIVE' : 'USCM COMMAND'}
            </span>
          </footer>
        </div>
      </Window.Content>
    </Window>
  );
};
