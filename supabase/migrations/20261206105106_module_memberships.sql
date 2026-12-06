-- Existing account role remains for compatibility; actual module membership controls access.
create table public.cash_modules (id text primary key check(id in ('personal','bdc')));
create table public.module_memberships (
 module_id text not null references public.cash_modules(id),
 user_id uuid not null references public.members(user_id),
 role text not null check(role in ('owner','admin')),
 primary key(module_id,user_id)
);
create index module_memberships_user_idx on public.module_memberships(user_id);
alter table public.cash_modules enable row level security;
alter table public.module_memberships enable row level security;
revoke all on public.cash_modules,public.module_memberships from public,anon,authenticated;
grant select on public.cash_modules,public.module_memberships to authenticated;
insert into public.cash_modules(id) values ('personal'),('bdc');
insert into public.module_memberships(module_id,user_id,role)
 select c.id,m.user_id,m.role from public.cash_modules c cross join public.members m where m.active;
create policy membership_self on public.module_memberships for select to authenticated
 using (user_id=(select auth.uid()) and exists(select 1 from public.members m where m.user_id=(select auth.uid()) and m.active));
create policy module_read on public.cash_modules for select to authenticated
 using (exists(select 1 from public.module_memberships mm where mm.module_id=cash_modules.id and mm.user_id=(select auth.uid())));
alter policy category_read on public.categories
 using (exists(select 1 from public.module_memberships mm where mm.module_id='personal' and mm.user_id=(select auth.uid())));
alter policy category_add on public.categories
 with check (exists(select 1 from public.module_memberships mm where mm.module_id='personal' and mm.user_id=(select auth.uid()) and mm.role='owner'));
alter policy category_edit on public.categories
 using (exists(select 1 from public.module_memberships mm where mm.module_id='personal' and mm.user_id=(select auth.uid()) and mm.role='owner'))
 with check (exists(select 1 from public.module_memberships mm where mm.module_id='personal' and mm.user_id=(select auth.uid()) and mm.role='owner'));
alter policy tx_read on public.transactions
 using (exists(select 1 from public.module_memberships mm where mm.module_id='personal' and mm.user_id=(select auth.uid())));
alter policy tx_add on public.transactions
 with check (created_by=(select auth.uid()) and not cancelled and exists(select 1 from public.module_memberships mm where mm.module_id='personal' and mm.user_id=(select auth.uid()) and (mm.role='owner' or kind='expense')));
alter policy tx_edit on public.transactions
 using (not cancelled and exists(select 1 from public.module_memberships mm where mm.module_id='personal' and mm.user_id=(select auth.uid()) and (mm.role='owner' or kind='expense')))
 with check (exists(select 1 from public.module_memberships mm where mm.module_id='personal' and mm.user_id=(select auth.uid()) and (mm.role='owner' or (kind='expense' and not cancelled))));
alter policy audit_read on public.transaction_audit
 using (exists(select 1 from public.module_memberships mm where mm.module_id='personal' and mm.user_id=(select auth.uid()) and mm.role='owner'));
