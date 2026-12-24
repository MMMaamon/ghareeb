// A member designs their own ghost from drawn parts. The idea of Ghareeb sets
// the limits: nobody uploads, writes or draws anything, and no part hints at a
// name, face, country, faith or team, or whether a member is a man or a woman. The numbered alias never changes,
// so a new look cannot hide who wrote something or imitate someone else.
//
// The four choices share one number with the figure, which stays the remainder
// of eight. Every older place that reads an avatar still finds the figure.
const figures86 = 8, skies86 = 13, scenes86 = 6, items86 = 8;
const looks86 = figures86 * skies86 * scenes86 * items86;
// People recognise each other by the look. The first hour is for trying things
// out, then it settles for a week.
const tryLook86 = 3600000, keepLook86 = 7 * ghDay;

const isLook86 = value => Number.isInteger(value) && value >= 0 && value < looks86;

/** Shows members as others see them, where no feed has done it already. */
function wearLooks86(c) {
  for (const row of c.rows) {
    const member = row.kind === 'dailyAvatar' && isLook86(row.data.avatar) ? c.members.get(row.actor) : null;
    if (member) { member.alias_avatar ??= member.avatar; member.avatar = row.data.avatar; }
  }
}

function lookWait86(row, now) {
  if (!row) return 0;
  const first = row.data.since ?? row.updated_at;
  return now - first < tryLook86 ? 0 : Math.max(0, first + keepLook86 - now);
}

function saveLook86(c, value) {
  if (!isLook86(value)) ghFail('gh_invalid');
  const row = c.rows.find(r => r.kind === 'dailyAvatar' && r.actor === c.me);
  if (row?.data.avatar === value) return;
  // Looks saved before this rule existed carry no date and may change now.
  const held = row && row.data.since !== undefined;
  if (held && lookWait86(row, c.now) > 0) ghFail('gh_look', 429);
  const since = held && c.now - row.data.since < tryLook86 ? row.data.since : c.now;
  c.save({ kind: 'dailyAvatar', id: c.me, actor: c.me, data: { avatar: value, since } });
}

/** When this member may change their look again. Shown to them alone. */
function ownLook86(c) {
  const row = c.rows.find(r => r.kind === 'dailyAvatar' && r.actor === c.me && r.data.since !== undefined);
  const wait = lookWait86(row, c.now);
  return wait ? { next: ghDate(c.now + wait) }
    : row && c.now - row.data.since < tryLook86 ? { until: ghDate(row.data.since + tryLook86) } : null;
}
