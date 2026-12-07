<script setup lang="ts">
// The card's payment stage. The provider's page is open outside the app; this waits under it and
// polls the Meld status until the payment is the provider's to report.
import { computed, onMounted } from "vue";
import type { QuoteView } from "../../../funding/quote-rows";
import { providerNameOf } from "../../../funding/top-up-projection";
import { useRequestsStore } from "../../../stores/requests";
import { useSessionStore } from "../../../stores/session";
import { cashAmount as cashText } from "../../../utils/cash";
import { fmtFiat, isMoneyAmount } from "../../../utils/money";
import ProviderPageScreen from "../../screens/ProviderPageScreen.vue";
import MeldPaymentOutcome from "./MeldPaymentOutcome.vue";

const props = defineProps<{
  quote: QuoteView | null;
  cashAmount: string;
  cancellable: boolean;
}>();
const emit = defineEmits<{ cancel: [] }>();

const session = useSessionStore();
const requests = useRequestsStore();

const provider = computed(() =>
  requests.foregroundRecord === null ? undefined : providerNameOf(requests.foregroundRecord),
);
const terms = computed(() => {
  const cash = cashText(props.cashAmount);
  const charge = props.quote;
  return charge !== null && isMoneyAmount(charge.amount)
    ? `${fmtFiat(charge.amount, charge.symbol)} for ${cash}`
    : cash;
});

onMounted(() => session.pollMeldStatus());
</script>

<template>
  <MeldPaymentOutcome>
    <ProviderPageScreen
      :heading="provider ? `Finish on ${provider}` : 'Finish your payment'"
      :terms="terms"
      :status="session.meldPayUrl ? 'Watching for your payment' : 'Preparing secure payment…'"
      hint="Paid already? It’ll show up here on its own."
      :open-label="provider ? `Open ${provider}` : 'Open payment page'"
      :page-name="provider ?? 'the payment page'"
      :can-open="!!session.meldPayUrl"
      :opening="session.meldPayPageOpening"
      :failure="session.meldPayPageFailure"
      cancel-label="Cancel top-up"
      :cancellable="cancellable"
      :notice="session.cancelNotice"
      @open="session.openMeldPayPage()"
      @cancel="emit('cancel')"
    />
  </MeldPaymentOutcome>
</template>
