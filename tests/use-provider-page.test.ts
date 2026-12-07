// A provider's page opened from the app: an opening is recorded only once the page is open, and a
// refusal is kept for the screen to word.

import { describe, expect, it, vi } from "vitest";
import { useProviderPage } from "../app/composables/useProviderPage";
import { openProviderPage, ProviderPageError } from "../lib/provider-page";

vi.mock("../lib/provider-page", async (original) => ({
  ...(await original<typeof import("../lib/provider-page")>()),
  openProviderPage: vi.fn(),
}));

const URL = "https://pay.test/checkout";

describe("useProviderPage", () => {
  it("opens the flow's page, then records the opening", async () => {
    const opened = vi.fn(async () => {});
    const page = useProviderPage(() => ({ url: URL, opened }));

    await page.open();

    expect(openProviderPage).toHaveBeenCalledExactlyOnceWith(URL);
    expect(opened).toHaveBeenCalledOnce();
    expect(page.failure.value).toBeNull();
    expect(page.opening.value).toBe(false);
  });

  it("keeps a refusal, records nothing, and forgets it on the next opening", async () => {
    const opened = vi.fn(async () => {});
    const page = useProviderPage(() => ({ url: URL, opened }));

    vi.mocked(openProviderPage).mockRejectedValueOnce(new ProviderPageError("denied", "refused"));
    await page.open();
    expect(page.failure.value).toBe("denied");
    expect(opened).not.toHaveBeenCalled();

    await page.open();
    expect(page.failure.value).toBeNull();
    expect(opened).toHaveBeenCalledOnce();
  });
});
