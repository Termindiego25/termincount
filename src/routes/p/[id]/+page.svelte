<script lang="ts">
	import PollResultView from './PollResultView.svelte';
	import type { PageData } from './$types';
	let { data }: { data: PageData } = $props();
</script>

{#key `${data.poll.id}:${data.canManage}`}
	<PollResultView {data} />
{/key}
