<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<!-- WCL customization: the employee home on the phone, same content as the desktop Overview page
  (wcl_employee_home.coffee): welcome card, counts of their own requests, latest requests and
  quick actions. Numbers come from GET /api/v1/wcl/my_requests. -->

<script setup lang="ts">
import { computed, onMounted, ref, useCssModule } from 'vue'

import CommonUserAvatar from '#shared/components/CommonUserAvatar/CommonUserAvatar.vue'
import { useLogoUrl } from '#shared/composables/useLogoUrl.ts'
import { useTicketCreateView } from '#shared/entities/ticket/composables/useTicketCreateView.ts'
import { useSessionStore } from '#shared/stores/session.ts'

interface RecentRequest {
  id: number
  number: string
  title: string
  group: string | null
  priority: string | null
  state: string | null
  state_type: string | null
  updated_at: string
}

interface MyRequests {
  counts: { total: number; open: number; in_progress: number; resolved: number }
  recent: RecentRequest[]
}

const session = useSessionStore()
const { logoUrl } = useLogoUrl()
const { ticketCreateEnabled } = useTicketCreateView()

const data = ref<MyRequests | null>(null)
const failed = ref(false)

onMounted(async () => {
  try {
    const response = await fetch('/api/v1/wcl/my_requests', {
      credentials: 'same-origin',
      headers: { Accept: 'application/json' },
    })
    if (!response.ok) throw new Error(String(response.status))
    data.value = (await response.json()) as MyRequests
  } catch {
    failed.value = true
  }
})

const loading = computed(() => !data.value && !failed.value)

const cards = computed(() => [
  { key: 'total', label: __('Total requests'), icon: 'layers', count: data.value?.counts.total },
  { key: 'open', label: __('Open'), icon: 'folder', count: data.value?.counts.open },
  {
    key: 'in_progress',
    label: __('In progress'),
    icon: 'refresh',
    count: data.value?.counts.in_progress,
  },
  { key: 'resolved', label: __('Resolved'), icon: 'check', count: data.value?.counts.resolved },
])

const statusGroup = (stateType: string | null) => {
  if (stateType === 'new') return 'open'
  if (stateType === 'closed') return 'resolved'
  return 'in_progress'
}

const style = useCssModule()

const statClass = (key: string) =>
  ({
    total: style.stat_total,
    open: style.stat_open,
    in_progress: style.stat_in_progress,
    resolved: style.stat_resolved,
  })[key]

const statusClass = (stateType: string | null) =>
  ({
    open: style.status_open,
    in_progress: style.status_in_progress,
    resolved: style.status_resolved,
  })[statusGroup(stateType)]

const icons: Record<string, string> = {
  layers: '<path d="m12 2 10 5-10 5L2 7z"/><path d="m2 17 10 5 10-5M2 12l10 5 10-5"/>',
  folder: '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>',
  refresh:
    '<path d="M21 12a9 9 0 0 1-15.5 6.2L3 16M3 12a9 9 0 0 1 15.5-6.2L21 8"/><path d="M21 3v5h-5M3 21v-5h5"/>',
  check: '<circle cx="12" cy="12" r="9"/><path d="m8 12 3 3 5-6"/>',
  plus: '<rect x="3" y="3" width="18" height="18" rx="3"/><path d="M12 8v8M8 12h8"/>',
  ticket:
    '<path d="M3 8a2 2 0 0 0 2-2h14a2 2 0 0 0 2 2v2a2 2 0 0 0 0 4v2a2 2 0 0 0-2 2H5a2 2 0 0 0-2-2v-2a2 2 0 0 0 0-4z"/><path d="M13 6v2M13 11v2M13 16v2"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
  chevron: '<path d="m9 6 6 6-6 6"/>',
  bell: '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.9 1.9 0 0 0 3.4 0"/>',
}
</script>

<template>
  <div :class="$style.page">
    <header :class="$style.appBar">
      <CommonLink link="/" :class="$style.brand">
        <img :src="logoUrl" alt="" aria-hidden="true" />
        <span>
          <strong>{{ $t('WorldCraft Logistics') }}</strong>
          <small>{{ $c.product_name }}</small>
        </span>
      </CommonLink>
      <CommonLink link="/notifications" :aria-label="$t('Notifications')" :class="$style.barButton">
        <!-- eslint-disable-next-line vue/no-v-html -->
        <svg viewBox="0 0 24 24" aria-hidden="true" v-html="icons.bell" />
      </CommonLink>
      <CommonLink link="/account" :aria-label="$t('Account')">
        <CommonUserAvatar v-if="session.user" :entity="session.user" size="small" personal />
      </CommonLink>
    </header>

    <div :class="$style.content">
      <section :class="$style.hero">
        <h1>
          {{
            session.user?.firstname
              ? $t('Welcome back, %s!', session.user.firstname)
              : $t('Welcome back!')
          }}
          <span aria-hidden="true">👋</span>
        </h1>
        <p>
          {{
            $t(
              'This is your %s. Create requests, track progress, and get help from the right team.',
              $c.product_name,
            )
          }}
        </p>
        <CommonLink v-if="ticketCreateEnabled" link="/tickets/create" :class="$style.cta">
          <!-- eslint-disable-next-line vue/no-v-html -->
          <svg viewBox="0 0 24 24" aria-hidden="true" v-html="icons.plus" />
          {{ $t('Create New Request') }}
        </CommonLink>
        <div :class="$style.heroPhoto" aria-hidden="true"></div>
      </section>

      <section :class="$style.stats" :aria-label="$t('Your requests')">
        <CommonLink
          v-for="card in cards"
          :key="card.key"
          link="/tickets/view"
          :class="[$style.stat, statClass(card.key)]"
        >
          <span :class="$style.statIcon">
            <!-- eslint-disable-next-line vue/no-v-html -->
            <svg viewBox="0 0 24 24" aria-hidden="true" v-html="icons[card.icon]" />
          </span>
          <span :class="$style.statText">
            <span :class="$style.statLabel">{{ $t(card.label) }}</span>
            <span :class="$style.statCount">
              <span v-if="loading" :class="$style.skeleton"></span>
              <template v-else-if="failed">–</template>
              <template v-else>{{ card.count || 0 }}</template>
            </span>
          </span>
        </CommonLink>
      </section>

      <section :class="$style.card">
        <div :class="$style.cardHead">
          <h2>{{ $t('Recent requests') }}</h2>
          <CommonLink v-if="data?.recent.length" link="/tickets/view" :class="$style.cardLink">
            {{ $t('View all') }}
          </CommonLink>
        </div>

        <div v-if="loading" class="flex justify-center py-6">
          <CommonIcon name="loading" animation="spin" />
        </div>
        <p v-else-if="failed" :class="$style.emptyText">
          {{ $t('Your requests could not be loaded. Please reload the page.') }}
        </p>
        <div v-else-if="!data?.recent.length" :class="$style.empty">
          <svg viewBox="0 0 64 64" aria-hidden="true" :class="$style.emptyArt">
            <rect x="8" y="12" width="40" height="32" rx="5" />
            <path d="M16 22h16M16 29h24M16 36h12" />
            <circle cx="46" cy="42" r="11" />
            <path d="M46 37v10M41 42h10" />
          </svg>
          <h3>{{ $t('No requests yet') }}</h3>
          <p :class="$style.emptyText">
            {{
              $t(
                "You haven't created any request. Tap the button below to submit your first request.",
              )
            }}
          </p>
          <CommonLink v-if="ticketCreateEnabled" link="/tickets/create" :class="$style.cta">
            <!-- eslint-disable-next-line vue/no-v-html -->
            <svg viewBox="0 0 24 24" aria-hidden="true" v-html="icons.plus" />
            {{ $t('Create Your First Request') }}
          </CommonLink>
        </div>
        <ul v-else :class="$style.recent">
          <li v-for="request in data.recent" :key="request.id">
            <CommonLink :link="`/tickets/${request.id}`" :class="$style.recentItem">
              <span :class="$style.recentMeta">
                #{{ request.number
                }}<template v-if="request.group"> · {{ request.group }}</template>
              </span>
              <span :class="$style.recentTitle">{{ request.title }}</span>
              <span :class="[$style.status, statusClass(request.state_type)]">
                {{ $t(request.state || '') }}
              </span>
            </CommonLink>
          </li>
        </ul>
      </section>

      <section :class="$style.card">
        <div :class="$style.cardHead">
          <h2>{{ $t('Quick Actions') }}</h2>
        </div>
        <nav :class="$style.actions" :aria-label="$t('Quick Actions')">
          <CommonLink v-if="ticketCreateEnabled" link="/tickets/create" :class="$style.action">
            <!-- eslint-disable-next-line vue/no-v-html -->
            <svg viewBox="0 0 24 24" aria-hidden="true" v-html="icons.plus" />
            <span>{{ $t('Create New Request') }}</span>
            <!-- eslint-disable-next-line vue/no-v-html -->
            <svg
              :class="$style.chevron"
              viewBox="0 0 24 24"
              aria-hidden="true"
              v-html="icons.chevron"
            />
          </CommonLink>
          <CommonLink link="/tickets/view" :class="$style.action">
            <!-- eslint-disable-next-line vue/no-v-html -->
            <svg viewBox="0 0 24 24" aria-hidden="true" v-html="icons.ticket" />
            <span>{{ $t('View My Tickets') }}</span>
            <!-- eslint-disable-next-line vue/no-v-html -->
            <svg
              :class="$style.chevron"
              viewBox="0 0 24 24"
              aria-hidden="true"
              v-html="icons.chevron"
            />
          </CommonLink>
          <CommonLink link="/search" :class="$style.action">
            <!-- eslint-disable-next-line vue/no-v-html -->
            <svg viewBox="0 0 24 24" aria-hidden="true" v-html="icons.search" />
            <span>{{ $t('Search my requests') }}</span>
            <!-- eslint-disable-next-line vue/no-v-html -->
            <svg
              :class="$style.chevron"
              viewBox="0 0 24 24"
              aria-hidden="true"
              v-html="icons.chevron"
            />
          </CommonLink>
        </nav>
      </section>
    </div>
  </div>
</template>

<style module>
.page {
  min-height: 100%;
  background: var(--wcl-surface);
  color: var(--wcl-text);
}

.page svg {
  fill: none;
  stroke: currentColor;
  stroke-width: 1.8;
  stroke-linecap: round;
  stroke-linejoin: round;
}

/* ---------- App bar ---------- */

.appBar {
  position: sticky;
  top: 0;
  z-index: 5;
  display: flex;
  align-items: center;
  gap: 12px;
  padding: calc(env(safe-area-inset-top) + 10px) 16px 10px;
  color: #fff;
  background: linear-gradient(180deg, #003c50, var(--wcl-navy-deep));
}

.brand {
  display: flex;
  flex: 1;
  align-items: center;
  gap: 10px;
  min-width: 0;
  color: #fff;
}

.brand img {
  width: 36px;
  height: 36px;
  padding: 2px;
  border-radius: 50%;
  object-fit: contain;
  background: #fff;
}

.brand span {
  display: flex;
  flex-direction: column;
  min-width: 0;
  line-height: 1.2;
}

.brand strong {
  font-size: 15px;
  font-weight: 700;
}

.brand small {
  overflow: hidden;
  color: #a9cbd6;
  font-size: 12px;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.barButton {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 40px;
  height: 40px;
  border-radius: 50%;
  color: #fff;
}

.barButton svg {
  width: 22px;
  height: 22px;
}

/* ---------- Content ---------- */

.content {
  display: flex;
  flex-direction: column;
  gap: 14px;
  padding: 16px 16px calc(80px + env(safe-area-inset-bottom));
}

.hero {
  position: relative;
  overflow: hidden;
  padding: 20px 18px 150px;
  border: 1px solid var(--wcl-border);
  border-radius: 16px;
  background: linear-gradient(180deg, #eaf5fb 0%, #dff0fa 100%);
}

.hero h1 {
  position: relative;
  z-index: 1;
  margin: 0 0 6px;
  color: var(--wcl-navy-deep);
  font-size: 24px;
  font-weight: 750;
  line-height: 1.2;
  letter-spacing: -0.02em;
}

.hero p {
  position: relative;
  z-index: 1;
  margin: 0 0 16px;
  color: #33495a;
  font-size: 15px;
  line-height: 1.5;
}

.heroPhoto {
  position: absolute;
  right: 0;
  bottom: 0;
  left: 0;
  height: 170px;
  background: url('/assets/images/wcl-hero-sm.jpg') 82% 100% / cover no-repeat;
  mask-image: linear-gradient(180deg, transparent 0%, #000 40%);
}

.cta {
  position: relative;
  z-index: 1;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  min-height: 48px;
  padding: 0 20px;
  border-radius: 10px;
  color: #fff;
  background: linear-gradient(90deg, var(--wcl-accent), var(--wcl-teal));
  font-size: 16px;
  font-weight: 650;
  box-shadow: 0 8px 18px -10px rgb(0 97 127 / 0.8);
}

.cta svg {
  width: 20px;
  height: 20px;
}

/* ---------- Counts ---------- */

.stats {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
}

.stat {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px;
  border: 1px solid transparent;
  border-radius: 14px;
  color: var(--wcl-text);
}

.statIcon {
  display: inline-flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: 40px;
  height: 40px;
  border-radius: 10px;
  background: rgb(255 255 255 / 0.8);
}

.statIcon svg {
  width: 22px;
  height: 22px;
}

.statText {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.statLabel {
  color: #33495a;
  font-size: 13px;
  font-weight: 550;
}

.statCount {
  font-size: 24px;
  font-weight: 750;
  line-height: 1.15;
  font-variant-numeric: tabular-nums;
}

.stat_total {
  border-color: #cfe6f1;
  background: #e6f3f8;
}

.stat_total .statIcon {
  color: var(--wcl-teal);
}

.stat_open {
  border-color: #f4e3bd;
  background: #fdf4e3;
}

.stat_open .statIcon {
  color: #b45309;
}

.stat_in_progress {
  border-color: #cfdff4;
  background: #eaf2fd;
}

.stat_in_progress .statIcon {
  color: #1d5fbf;
}

.stat_resolved {
  border-color: #c9e8d4;
  background: #e8f6ee;
}

.stat_resolved .statIcon {
  color: #15803d;
}

.skeleton {
  display: inline-block;
  width: 28px;
  height: 22px;
  border-radius: 6px;
  background: rgb(0 43 57 / 0.1);
}

/* ---------- Cards ---------- */

.card {
  padding: 16px;
  border: 1px solid var(--wcl-border);
  border-radius: 16px;
  background: #fff;
}

.cardHead {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 10px;
}

.cardHead h2 {
  margin: 0;
  font-size: 18px;
  font-weight: 650;
}

.cardLink {
  color: var(--wcl-teal);
  font-size: 14px;
  font-weight: 600;
}

.recent {
  margin: 0 -16px -16px;
  padding: 0;
  list-style: none;
}

.recent li + li {
  border-top: 1px solid var(--wcl-border);
}

.recentItem {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 4px;
  padding: 12px 16px;
}

.recentMeta {
  color: var(--wcl-text-muted);
  font-size: 13px;
}

.recentTitle {
  font-size: 15px;
  font-weight: 600;
}

.status {
  padding: 2px 10px;
  border-radius: 999px;
  font-size: 12.5px;
  font-weight: 600;
  text-transform: capitalize;
}

.status_open {
  color: #a16207;
  background: #fdf4e3;
}

.status_in_progress {
  color: #1d5fbf;
  background: #eaf2fd;
}

.status_resolved {
  color: #15803d;
  background: #e8f6ee;
}

.empty {
  display: flex;
  flex-direction: column;
  align-items: center;
  padding: 8px 0 4px;
  text-align: center;
}

.empty h3 {
  margin: 10px 0 4px;
  font-size: 17px;
  font-weight: 650;
}

.emptyText {
  margin: 0 0 14px;
  color: var(--wcl-text-muted);
  font-size: 14px;
  line-height: 1.5;
}

.emptyArt {
  width: 72px;
  height: 72px;
  color: var(--wcl-teal);
}

.actions {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.action {
  display: flex;
  align-items: center;
  gap: 12px;
  min-height: 50px;
  padding: 0 14px;
  border: 1px solid var(--wcl-border);
  border-radius: 10px;
  color: var(--wcl-text);
  font-size: 15px;
  font-weight: 550;
}

.action > svg:first-child {
  width: 20px;
  height: 20px;
  color: var(--wcl-teal);
}

.action span {
  flex: 1;
}

.chevron {
  width: 16px;
  height: 16px;
  color: var(--wcl-text-muted);
}
</style>
