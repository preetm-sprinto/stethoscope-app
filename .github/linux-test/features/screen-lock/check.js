// Screen lock: what one scan of the agent reports for the lock fields.
//   expected argument: the lock time in seconds, or -1 for "never locks"
const LIMIT = 900; // a 15-minute policy, as most orgs use

module.exports = {
  columns: `screenLockDelay / screenLock / screenIdle<=${LIMIT}s`,

  want(arg) {
    const seconds = Number(arg);
    return { delay: seconds, lock: seconds > 0, idle: seconds > 0 && seconds <= LIMIT };
  },

  // the resolvers as GraphQL calls them, sharing one context like one scan
  async run(load) {
    const LinuxDevice = load("src/resolvers/platform/LinuxDevice.js").default;
    const LinuxSecurity = load("src/resolvers/platform/LinuxSecurity.js").default;
    const context = {};
    return {
      delay: await LinuxDevice.screenLockDelay(null, {}, context),
      lock: await LinuxSecurity.screenLock(null, {}, context),
      idle: await LinuxSecurity.screenIdle(null, { screenIdle: `<=${LIMIT}` }, context),
    };
  },

  // the PR's raw collector output, in the shape of the test fixtures
  async raw(load) {
    const { sessionDesktop } = load("src/lib/screenLock/linux.js");
    const kmd = load("src/lib/kmd.js").default;
    const { kind } = sessionDesktop(process.env);
    if (!kind) return { kind: null };
    const result = await kmd(`screen-lock/${kind}`, {});
    return { kind, screen: result && result.screen };
  },
};
