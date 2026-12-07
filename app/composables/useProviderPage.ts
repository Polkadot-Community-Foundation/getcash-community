// A provider's page, opened outside the app for whichever flow owns it: the flow says which page
// and what an opening records, and reads back whether one is under way and why the last one failed.

import { ref } from "vue";
import {
  openProviderPage,
  ProviderPageError,
  type ProviderPageFailure,
} from "~~/lib/provider-page";

export interface ProviderPage {
  url: string;
  /** Records that the page was opened. */
  opened: () => Promise<void>;
}

/** `page` is read once per opening, so what an opening records is what it opened. */
export function useProviderPage(page: () => ProviderPage | null) {
  const opening = ref(false);
  const failure = ref<ProviderPageFailure | null>(null);

  async function open(): Promise<void> {
    const target = page();
    if (target === null || opening.value) return;
    opening.value = true;
    failure.value = null;
    try {
      await openProviderPage(target.url);
    } catch (error: unknown) {
      failure.value = error instanceof ProviderPageError ? error.kind : "unavailable";
      return;
    } finally {
      opening.value = false;
    }
    await target.opened();
  }

  return { opening, failure, open };
}
