import { NETWORK } from "@getsome/core";
import { afterEach, describe, expect, it, vi } from "vitest";

vi.mock("../lib/faucet", () => ({ isFaucetConfigured: () => true }));

import { isDemoBuild } from "../app/utils/demo";

// Reads the network the tree is built for, unmocked: skipped on a test network, and on a
// production network's facts (build-site's chain-overlay) it holds the build to no demo.
describe("a build for a network that is not a test network", () => {
  afterEach(() => vi.unstubAllEnvs());

  it.skipIf(NETWORK.testnet)("is no demo, even on a dev server with a faucet", () => {
    vi.stubEnv("DEV", true);
    expect(isDemoBuild()).toBe(false);
  });
});
