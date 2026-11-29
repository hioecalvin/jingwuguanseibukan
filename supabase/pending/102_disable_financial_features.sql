-- Disable financial workflows without deleting history or disabling enrollment.
begin;
set local lock_timeout='5s';
set local statement_timeout='60s';
do $$begin
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.adjust_current_membership_fee(uuid,numeric,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'5b61ba5d68da6b2d5d0fa45fe2788d6f35f5e004a432c9503b0cea05ea0ed940' then raise exception 'Routine baseline changed: adjust_current_membership_fee';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.adjust_unpaid_subscription_charge(uuid,numeric,numeric,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'a6915cc1264fa1ebd30a258841bbaf0131739d237a0b359c611c251c7771d79e' then raise exception 'Routine baseline changed: adjust_unpaid_subscription_charge';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.apply_membership_fee_adjustment(uuid,numeric,text,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'f95dc7db4f1333389443c76d43f265b8fda0e668512b6ac3c64666e11a52d76e' then raise exception 'Routine baseline changed: apply_membership_fee_adjustment';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.cancel_dojo_settlement(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'c54f7b23f0aae7d487f93f506726795b09010634b7051fde8afc7c609c20b2e2' then raise exception 'Routine baseline changed: cancel_dojo_settlement';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.create_dojo_settlement(uuid,date,uuid[],text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'3ee66f60bfcd0c80b72a1d86d24f14e41872f998a0085efcdda9b0f248411b27' then raise exception 'Routine baseline changed: create_dojo_settlement';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.enforce_full_membership_payment()'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'235f31c5ce1e59c09ffba8085ec0f0f6b601f7ed79f2f50ea71017b447e98f4f' then raise exception 'Routine baseline changed: enforce_full_membership_payment';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.enforce_full_payment_confirmation()'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'c41d1c2a10a41842bdfca27d77ee6a7ab745234cb0f707c3f4a8b39a2fdb933d' then raise exception 'Routine baseline changed: enforce_full_payment_confirmation';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.enforce_payment_group_review()'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'ab07e091ee77f5c1f532d5f71a9ff9004d706ee04949967e6938ba6c90764870' then raise exception 'Routine baseline changed: enforce_payment_group_review';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.generate_and_notify_monthly_subscriptions(uuid,date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'256b559f2b32cdc47ad3adbacf5f898de97c46137047dcfb0c530a89d1f80bf8' then raise exception 'Routine baseline changed: generate_and_notify_monthly_subscriptions';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.generate_dojo_monthly_subscription_charges(uuid,date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'5a47ae101329a65296aced4ba9b0784210e1b6df69236198b8dfd361395c5f0c' then raise exception 'Routine baseline changed: generate_dojo_monthly_subscription_charges';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_admin_member_subscription_summary(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'c8b3b778bd1c6c84aa47a5543c4f4ec3fd01f6654737624e2f16eca12c543633' then raise exception 'Routine baseline changed: get_admin_member_subscription_summary';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_dojo_admin_settlements(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'b5caf65296cdf01b40bd62b5885d667d4b544cbc1168d778d5ac91e7112b1817' then raise exception 'Routine baseline changed: get_dojo_admin_settlements';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_dojo_financial_report(uuid,date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'eae63547d1efa7e1f6bf5629dbac4fe1f9c5b4cd19a29eb2a9152df7efa10b72' then raise exception 'Routine baseline changed: get_dojo_financial_report';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_dojo_monthly_payment_summary(uuid,date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'d37e5b31beb549f3e0ecc8f297c8639b72bb7b8ab1e4298bf3a894badf9e32e7' then raise exception 'Routine baseline changed: get_dojo_monthly_payment_summary';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_dojo_payment_confirmations(uuid,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'bca939b17bcb3ebf2f68761d606d5b7b137980cd4d34ba1ab1ecea1bae592098' then raise exception 'Routine baseline changed: get_dojo_payment_confirmations';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_dojo_receiving_account(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'7eb91f111cd6d741cf857223c37b881d5f6ff807fac6c41a06cdf9fe78aa8360' then raise exception 'Routine baseline changed: get_dojo_receiving_account';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_dojo_settlement_configs()'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'4468844caab464b109d631afa68864c232d19e845b47b5d1f5c1926a55ffbcf8' then raise exception 'Routine baseline changed: get_dojo_settlement_configs';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_dojo_settlement_item_details(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'05b09fb797f38fc4eaa4f3b7c0f113d306f9273d4b7b1191bc588bc93568e7b3' then raise exception 'Routine baseline changed: get_dojo_settlement_item_details';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_dojo_settlement_items(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'a2f172dd2c0cb9bc057409833343fa579fcca08ba24fa6f9d7e4f8905ec5f86a' then raise exception 'Routine baseline changed: get_dojo_settlement_items';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_membership_subscription_rate(uuid,date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'c30245fb7207b5ac44a8bb46d5563fd8ccf847c30660d89eabef32b7796d6d75' then raise exception 'Routine baseline changed: get_membership_subscription_rate';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_my_charge_receiving_account(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'96571ebcd8f2f0ee246a079e967c7eefbd76802a6805bc73f6967395aaaa8b3f' then raise exception 'Routine baseline changed: get_my_charge_receiving_account';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_my_dojo_settlement_config(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'4514401e6a5efda08275343300d68533d5a7a4597beae920a4599081ef91b99a' then raise exception 'Routine baseline changed: get_my_dojo_settlement_config';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_my_payment_confirmations()'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'0585ce1a173022bce41ef518c53528c771ba19f656e3efa3f2e172ec36c3a7ef' then raise exception 'Routine baseline changed: get_my_payment_confirmations';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_my_settlement_destinations()'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'f442c33668993d4cdc5ef1c0b21b70aa26bfc6bd8c28160e53b24cba6c7afc39' then raise exception 'Routine baseline changed: get_my_settlement_destinations';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_pending_advance_payment_groups(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'022202ca791113db193177bf9b28d75f4911d9b6d6ef14d49230ed9edf5e8aa8' then raise exception 'Routine baseline changed: get_pending_advance_payment_groups';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_settlement_destination_account(uuid,uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'4b9b50e7b7c45934a1a0c2437bd4c09e2c04563567f98a7dd08eab1b4e1faf2a' then raise exception 'Routine baseline changed: get_settlement_destination_account';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_settlement_eligible_payment_details(uuid,date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'57073724a12f18c355ece61be23943cefbafbad82b3bc8e26f87dda3640a23a3' then raise exception 'Routine baseline changed: get_settlement_eligible_payment_details';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_settlement_eligible_payments(uuid,date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'0d50248e2fd744e741f0efaddbad43323ce9df7d65186d78cf79c0aecc0c45a3' then raise exception 'Routine baseline changed: get_settlement_eligible_payments';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.get_super_admin_settlements()'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'f326a431f467bfd6a23cd65a6630936397555de66d3f5fc2f690af64425d12f4' then raise exception 'Routine baseline changed: get_super_admin_settlements';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.nominate_settlement_destination(uuid,uuid,text,text,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'2bae95f8a4d00bfcb93b118d46dc711dc80639dc213c2d02ab0f9a7882414e4a' then raise exception 'Routine baseline changed: nominate_settlement_destination';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.notify_monthly_subscription_charges(uuid,date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'caf12a7ac864ee626fff81c0856971da80f16b15a18491f673410f44d9f13a4f' then raise exception 'Routine baseline changed: notify_monthly_subscription_charges';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.notify_unpaid_subscription_reminders(uuid,date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'c359a046b15be8494c58013d6d385b6377551882c762ddb30542cc3050c20434' then raise exception 'Routine baseline changed: notify_unpaid_subscription_reminders';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.quote_advance_subscription_payment(uuid,date,integer,date[])'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'a9cbb3713f01e37ecaccbe88f8d72bd47a17ed6a1ed0d059fe0763583d55ce86' then raise exception 'Routine baseline changed: quote_advance_subscription_payment';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.record_advance_subscription_payment(uuid,date,integer,jsonb,numeric,date,text,text,text,date[])'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'ef024eab9ff36d4e51b9a56200000e551f11fd49dc83ad914297ef31c435fe70' then raise exception 'Routine baseline changed: record_advance_subscription_payment';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.record_membership_payment(uuid,numeric,text,text,date,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'7578a7d0522b9ee29b48ae3d47d9173e55065ef7305fe45027aa03547309a07f' then raise exception 'Routine baseline changed: record_membership_payment';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.remove_member_subscription_rate(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'d8707b2a71b3ca56bb0a38e5f92da46f8f627eb6022e0be44a084c432d0ea4ef' then raise exception 'Routine baseline changed: remove_member_subscription_rate';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.review_advance_subscription_payment(uuid,text,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'431e030ea16fcea6c8208b589b168c665a5fbc0af18a94d0ea17e8bfc3bc9628' then raise exception 'Routine baseline changed: review_advance_subscription_payment';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.review_dojo_settlement(uuid,text,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'a0e42fd3bbb5af301d8ac19c3e172edf4aab0cf6d84912c815eeb476ca1011e0' then raise exception 'Routine baseline changed: review_dojo_settlement';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.review_membership_payment_confirmation(uuid,text,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'1ad12758d8a0ac782e4aaa6b4a05521a28868767cf2969c3eeefc4cba8208de1' then raise exception 'Routine baseline changed: review_membership_payment_confirmation';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.run_monthly_subscription_job(date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'6f21fdde08ce111bc692f489038ec8bd577647125c74138181baef9d0a9c52ee' then raise exception 'Routine baseline changed: run_monthly_subscription_job';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.run_subscription_reminder_job(date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'55c050975f0ebac3862c2dd05a3b4047b4cc79c197e4460c70c2bd3244d5d780' then raise exception 'Routine baseline changed: run_subscription_reminder_job';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.set_dojo_receiving_account(uuid,text,text,text,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'01ecf92f731c079c056b47e80810a8d6767be73756ff12f6dd267c5211bf3f8a' then raise exception 'Routine baseline changed: set_dojo_receiving_account';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.set_dojo_settlement_transfer(uuid,date,text,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'b4e26c8b687975dda54b561fbb0b4f88807ac87a98e7d8e8367bcdd3eaaa59cc' then raise exception 'Routine baseline changed: set_dojo_settlement_transfer';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.set_dojo_subscription_rate(uuid,numeric,date,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'7ce48fcee73e7068f9d8c584e018695a00cd08861f67b16ca829446ab9645f33' then raise exception 'Routine baseline changed: set_dojo_subscription_rate';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.set_member_subscription_rate(uuid,numeric,date,date,text,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'a46c525bd9f39e1e9a87949da11311635523b778865738b1c34633e254fe27b4' then raise exception 'Routine baseline changed: set_member_subscription_rate';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.submit_advance_subscription_payment(uuid,date,integer,jsonb,numeric,date,text,text,date[])'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'adb17ff5ad63ea9d0f0090d6eb32190e23e2dd396de35e79dc6e988164787c88' then raise exception 'Routine baseline changed: submit_advance_subscription_payment';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.submit_dojo_settlement(uuid)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'68b7109d44bf6cc428780650964f5475013dab2bccc7ded065d73f70b028dcaf' then raise exception 'Routine baseline changed: submit_dojo_settlement';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.submit_membership_payment_confirmation(uuid,numeric,text,date,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'5b263296f50cd9712434f7857f26e50af6fb7d44fa486cada02de1686fb77470' then raise exception 'Routine baseline changed: submit_membership_payment_confirmation';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.system_generate_monthly_subscriptions(date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'224f1a8db721b830f6b6fa157df17e5e3b8f764622d9a3df01f56f80970b28c9' then raise exception 'Routine baseline changed: system_generate_monthly_subscriptions';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.system_notify_unpaid_subscriptions(date)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'0ce70c844a885a2dfcbfb7338f604a0b5ce6c7254370307a1890231425bfbae5' then raise exception 'Routine baseline changed: system_notify_unpaid_subscriptions';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.update_dojo_settlement_config(uuid,boolean,numeric)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'e9f49e13a8b37d8e48a66d9b126139b7457d5a41117e826d5820da6010474ee1' then raise exception 'Routine baseline changed: update_dojo_settlement_config';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.review_membership_break_request(uuid,text,text)'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'b0bfdf8f7ca1644e9fdb413f478830bb9ab78e86e9296968cfe1ea540908ca43' then raise exception 'Routine baseline changed: review_membership_break_request';end if;
if encode(extensions.digest(convert_to(replace(pg_get_functiondef('public.claim_next_email()'::regprocedure),chr(13),''),'UTF8'),'sha256'),'hex')<>'d3c38aaa3b770067e0bcf0400a535b055fd0b764ea462299e22dd11b7cc9471a' then raise exception 'Routine baseline changed: claim_next_email';end if;
end$$;
create schema finance_disabled_private;
revoke all on schema finance_disabled_private from public,anon,authenticated,service_role;
create table finance_disabled_private.previous_routines(identity text primary key,definition text not null,acl aclitem[],saved_at timestamptz not null default transaction_timestamp());
alter table finance_disabled_private.previous_routines enable row level security;
alter table finance_disabled_private.previous_routines force row level security;
revoke all on finance_disabled_private.previous_routines from public,anon,authenticated,service_role;
insert into finance_disabled_private.previous_routines select p.oid::regprocedure::text,pg_get_functiondef(p.oid),p.proacl,transaction_timestamp() from pg_proc p where p.oid in('public.adjust_current_membership_fee(uuid,numeric,text)'::regprocedure,'public.adjust_unpaid_subscription_charge(uuid,numeric,numeric,text)'::regprocedure,'public.apply_membership_fee_adjustment(uuid,numeric,text,text)'::regprocedure,'public.cancel_dojo_settlement(uuid)'::regprocedure,'public.create_dojo_settlement(uuid,date,uuid[],text)'::regprocedure,'public.enforce_full_membership_payment()'::regprocedure,'public.enforce_full_payment_confirmation()'::regprocedure,'public.enforce_payment_group_review()'::regprocedure,'public.generate_and_notify_monthly_subscriptions(uuid,date)'::regprocedure,'public.generate_dojo_monthly_subscription_charges(uuid,date)'::regprocedure,'public.get_admin_member_subscription_summary(uuid)'::regprocedure,'public.get_dojo_admin_settlements(uuid)'::regprocedure,'public.get_dojo_financial_report(uuid,date)'::regprocedure,'public.get_dojo_monthly_payment_summary(uuid,date)'::regprocedure,'public.get_dojo_payment_confirmations(uuid,text)'::regprocedure,'public.get_dojo_receiving_account(uuid)'::regprocedure,'public.get_dojo_settlement_configs()'::regprocedure,'public.get_dojo_settlement_item_details(uuid)'::regprocedure,'public.get_dojo_settlement_items(uuid)'::regprocedure,'public.get_membership_subscription_rate(uuid,date)'::regprocedure,'public.get_my_charge_receiving_account(uuid)'::regprocedure,'public.get_my_dojo_settlement_config(uuid)'::regprocedure,'public.get_my_payment_confirmations()'::regprocedure,'public.get_my_settlement_destinations()'::regprocedure,'public.get_pending_advance_payment_groups(uuid)'::regprocedure,'public.get_settlement_destination_account(uuid,uuid)'::regprocedure,'public.get_settlement_eligible_payment_details(uuid,date)'::regprocedure,'public.get_settlement_eligible_payments(uuid,date)'::regprocedure,'public.get_super_admin_settlements()'::regprocedure,'public.nominate_settlement_destination(uuid,uuid,text,text,text)'::regprocedure,'public.notify_monthly_subscription_charges(uuid,date)'::regprocedure,'public.notify_unpaid_subscription_reminders(uuid,date)'::regprocedure,'public.quote_advance_subscription_payment(uuid,date,integer,date[])'::regprocedure,'public.record_advance_subscription_payment(uuid,date,integer,jsonb,numeric,date,text,text,text,date[])'::regprocedure,'public.record_membership_payment(uuid,numeric,text,text,date,text)'::regprocedure,'public.remove_member_subscription_rate(uuid)'::regprocedure,'public.review_advance_subscription_payment(uuid,text,text)'::regprocedure,'public.review_dojo_settlement(uuid,text,text)'::regprocedure,'public.review_membership_payment_confirmation(uuid,text,text)'::regprocedure,'public.run_monthly_subscription_job(date)'::regprocedure,'public.run_subscription_reminder_job(date)'::regprocedure,'public.set_dojo_receiving_account(uuid,text,text,text,text)'::regprocedure,'public.set_dojo_settlement_transfer(uuid,date,text,text)'::regprocedure,'public.set_dojo_subscription_rate(uuid,numeric,date,text)'::regprocedure,'public.set_member_subscription_rate(uuid,numeric,date,date,text,text)'::regprocedure,'public.submit_advance_subscription_payment(uuid,date,integer,jsonb,numeric,date,text,text,date[])'::regprocedure,'public.submit_dojo_settlement(uuid)'::regprocedure,'public.submit_membership_payment_confirmation(uuid,numeric,text,date,text)'::regprocedure,'public.system_generate_monthly_subscriptions(date)'::regprocedure,'public.system_notify_unpaid_subscriptions(date)'::regprocedure,'public.update_dojo_settlement_config(uuid,boolean,numeric)'::regprocedure,'public.review_membership_break_request(uuid,text,text)'::regprocedure,'public.claim_next_email()'::regprocedure);

create function finance_disabled_private.deny_finance_write() returns trigger language plpgsql set search_path=pg_catalog as $$
begin raise exception using errcode='55000',message='Payments and subscriptions are disabled.';end$$;
create function finance_disabled_private.is_financial_message(item jsonb) returns boolean language sql immutable set search_path=pg_catalog as $$
 select coalesce(concat_ws(' ',item->>'type',item->>'event_type',item->>'notification_type',item->>'email_type',item->>'template_key',item->>'reference_type',item->>'document_group',item#>>'{template_data,type}',item#>>'{template_data,event_type}',item#>>'{template_data,notification_type}',item#>>'{payload,type}',item#>>'{payload,event_type}',item#>>'{payload,notification_type}') ~* '(subscription|payment|settlement|billing|fee_adjust|finance)',false)
 or coalesce(concat_ws(' ',item->>'link',item->>'url',item->>'action_url',item#>>'{template_data,link}',item#>>'{template_data,url}',item#>>'{template_data,action_url}',item#>>'{payload,link}',item#>>'{payload,url}',item#>>'{payload,action_url}') ~* '/(subscription|admin/(subscriptions|payments|settlements))([/?#[:space:]]|$)',false)
$$;
create function finance_disabled_private.hold_financial_message() returns trigger language plpgsql security definer set search_path=pg_catalog as $$
begin
 if finance_disabled_private.is_financial_message(to_jsonb(new)) or (tg_op='UPDATE' and finance_disabled_private.is_financial_message(to_jsonb(old))) then return null;end if;
 return new;
end$$;
create function finance_disabled_private.guard_dojo_finance_fields() returns trigger language plpgsql set search_path=pg_catalog as $$
begin
 if tg_op='INSERT' then
  if coalesce(new.requires_superadmin_share,false) or coalesce(new.superadmin_share_percent,0)<>0 then raise exception using errcode='55000',message='Settlement settings are disabled.';end if;
 elsif (new.requires_superadmin_share,new.superadmin_share_percent) is distinct from (old.requires_superadmin_share,old.superadmin_share_percent) then
  raise exception using errcode='55000',message='Settlement settings are disabled.';
 end if;
 return new;
end$$;
revoke all on all functions in schema finance_disabled_private from public,anon,authenticated,service_role;
create trigger finance_disabled_dojo_fields before insert or update on public.dojos for each row execute function finance_disabled_private.guard_dojo_finance_fields();
revoke insert,update,delete,truncate on public.dojo_receiving_accounts from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.dojo_receiving_accounts for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.dojo_settlement_config_history from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.dojo_settlement_config_history for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.dojo_settlement_items from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.dojo_settlement_items for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.dojo_settlements from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.dojo_settlements for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.dojo_subscription_rate_history from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.dojo_subscription_rate_history for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.dojo_subscription_settings from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.dojo_subscription_settings for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.membership_fee_adjustment_history from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.membership_fee_adjustment_history for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.membership_payment_confirmations from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.membership_payment_confirmations for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.membership_payments from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.membership_payments for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.membership_subscription_charges from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.membership_subscription_charges for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.membership_subscription_overrides from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.membership_subscription_overrides for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on public.subscription_reminder_log from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on public.subscription_reminder_log for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on settlement_private.destinations from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on settlement_private.destinations for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on settlement_private.nominations from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on settlement_private.nominations for each statement execute function finance_disabled_private.deny_finance_write();
revoke insert,update,delete,truncate on settlement_private.scopes from public,anon,authenticated,service_role;
create trigger finance_disabled_writes before insert or update or delete or truncate on settlement_private.scopes for each statement execute function finance_disabled_private.deny_finance_write();
revoke all on function public.adjust_current_membership_fee(uuid,numeric,text) from public,anon,authenticated,service_role;
revoke all on function public.adjust_unpaid_subscription_charge(uuid,numeric,numeric,text) from public,anon,authenticated,service_role;
revoke all on function public.apply_membership_fee_adjustment(uuid,numeric,text,text) from public,anon,authenticated,service_role;
revoke all on function public.cancel_dojo_settlement(uuid) from public,anon,authenticated,service_role;
revoke all on function public.create_dojo_settlement(uuid,date,uuid[],text) from public,anon,authenticated,service_role;
revoke all on function public.enforce_full_membership_payment() from public,anon,authenticated,service_role;
revoke all on function public.enforce_full_payment_confirmation() from public,anon,authenticated,service_role;
revoke all on function public.enforce_payment_group_review() from public,anon,authenticated,service_role;
revoke all on function public.generate_and_notify_monthly_subscriptions(uuid,date) from public,anon,authenticated,service_role;
revoke all on function public.generate_dojo_monthly_subscription_charges(uuid,date) from public,anon,authenticated,service_role;
revoke all on function public.get_admin_member_subscription_summary(uuid) from public,anon,authenticated,service_role;
revoke all on function public.get_dojo_admin_settlements(uuid) from public,anon,authenticated,service_role;
revoke all on function public.get_dojo_financial_report(uuid,date) from public,anon,authenticated,service_role;
revoke all on function public.get_dojo_monthly_payment_summary(uuid,date) from public,anon,authenticated,service_role;
revoke all on function public.get_dojo_payment_confirmations(uuid,text) from public,anon,authenticated,service_role;
revoke all on function public.get_dojo_receiving_account(uuid) from public,anon,authenticated,service_role;
revoke all on function public.get_dojo_settlement_configs() from public,anon,authenticated,service_role;
revoke all on function public.get_dojo_settlement_item_details(uuid) from public,anon,authenticated,service_role;
revoke all on function public.get_dojo_settlement_items(uuid) from public,anon,authenticated,service_role;
revoke all on function public.get_membership_subscription_rate(uuid,date) from public,anon,authenticated,service_role;
revoke all on function public.get_my_charge_receiving_account(uuid) from public,anon,authenticated,service_role;
revoke all on function public.get_my_dojo_settlement_config(uuid) from public,anon,authenticated,service_role;
revoke all on function public.get_my_payment_confirmations() from public,anon,authenticated,service_role;
revoke all on function public.get_my_settlement_destinations() from public,anon,authenticated,service_role;
revoke all on function public.get_pending_advance_payment_groups(uuid) from public,anon,authenticated,service_role;
revoke all on function public.get_settlement_destination_account(uuid,uuid) from public,anon,authenticated,service_role;
revoke all on function public.get_settlement_eligible_payment_details(uuid,date) from public,anon,authenticated,service_role;
revoke all on function public.get_settlement_eligible_payments(uuid,date) from public,anon,authenticated,service_role;
revoke all on function public.get_super_admin_settlements() from public,anon,authenticated,service_role;
revoke all on function public.nominate_settlement_destination(uuid,uuid,text,text,text) from public,anon,authenticated,service_role;
revoke all on function public.notify_monthly_subscription_charges(uuid,date) from public,anon,authenticated,service_role;
revoke all on function public.notify_unpaid_subscription_reminders(uuid,date) from public,anon,authenticated,service_role;
revoke all on function public.quote_advance_subscription_payment(uuid,date,integer,date[]) from public,anon,authenticated,service_role;
revoke all on function public.record_advance_subscription_payment(uuid,date,integer,jsonb,numeric,date,text,text,text,date[]) from public,anon,authenticated,service_role;
revoke all on function public.record_membership_payment(uuid,numeric,text,text,date,text) from public,anon,authenticated,service_role;
revoke all on function public.remove_member_subscription_rate(uuid) from public,anon,authenticated,service_role;
revoke all on function public.review_advance_subscription_payment(uuid,text,text) from public,anon,authenticated,service_role;
revoke all on function public.review_dojo_settlement(uuid,text,text) from public,anon,authenticated,service_role;
revoke all on function public.review_membership_payment_confirmation(uuid,text,text) from public,anon,authenticated,service_role;
revoke all on function public.run_monthly_subscription_job(date) from public,anon,authenticated,service_role;
revoke all on function public.run_subscription_reminder_job(date) from public,anon,authenticated,service_role;
revoke all on function public.set_dojo_receiving_account(uuid,text,text,text,text) from public,anon,authenticated,service_role;
revoke all on function public.set_dojo_settlement_transfer(uuid,date,text,text) from public,anon,authenticated,service_role;
revoke all on function public.set_dojo_subscription_rate(uuid,numeric,date,text) from public,anon,authenticated,service_role;
revoke all on function public.set_member_subscription_rate(uuid,numeric,date,date,text,text) from public,anon,authenticated,service_role;
revoke all on function public.submit_advance_subscription_payment(uuid,date,integer,jsonb,numeric,date,text,text,date[]) from public,anon,authenticated,service_role;
revoke all on function public.submit_dojo_settlement(uuid) from public,anon,authenticated,service_role;
revoke all on function public.submit_membership_payment_confirmation(uuid,numeric,text,date,text) from public,anon,authenticated,service_role;
revoke all on function public.system_generate_monthly_subscriptions(date) from public,anon,authenticated,service_role;
revoke all on function public.system_notify_unpaid_subscriptions(date) from public,anon,authenticated,service_role;
revoke all on function public.update_dojo_settlement_config(uuid,boolean,numeric) from public,anon,authenticated,service_role;
create trigger finance_disabled_messages before insert or update on public.email_outbox for each row execute function finance_disabled_private.hold_financial_message();
create trigger finance_disabled_messages before insert or update on public.notification_outbox for each row execute function finance_disabled_private.hold_financial_message();
create trigger finance_disabled_messages before insert or update on public.notifications for each row execute function finance_disabled_private.hold_financial_message();
CREATE OR REPLACE FUNCTION public.review_membership_break_request(target_request_id uuid, decision text, rejection_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  break_request public.membership_break_requests%rowtype;
  membership public.class_memberships%rowtype;
  current_month date;
  next_month date;
  current_charge_id uuid;
  current_charge_status text;
  payment_exists boolean := false;
  effective_date date;
  activation text;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  decision := lower(trim(decision));
  if decision not in ('approved', 'rejected') then
    raise exception 'Decision must be approved or rejected';
  end if;

  select *
  into break_request
  from public.membership_break_requests
  where id = target_request_id
  for update;

  if not found then
    raise exception 'Break request not found';
  end if;
  if break_request.status <> 'pending' then
    raise exception 'This Break request has already been reviewed';
  end if;

  select *
  into membership
  from public.class_memberships
  where id = break_request.membership_id
  for update;

  if not found then
    raise exception 'Membership not found';
  end if;

  if not (
    public.is_super_admin()
    or public.is_class_admin(membership.class_id, membership.dojo_id)
  ) then
    raise exception 'Not authorised to review this Break request';
  end if;

  if decision = 'rejected' then
    if rejection_note is null or trim(rejection_note) = '' then
      raise exception 'Rejection reason is required';
    end if;

    update public.membership_break_requests
    set
      status = 'rejected',
      reviewed_by = auth.uid(),
      reviewed_at = now(),
      rejection_reason = trim(rejection_note),
      effective_from = null,
      activation_type = null,
      updated_at = now()
    where id = target_request_id;

    return jsonb_build_object(
      'success', true,
      'decision', 'rejected',
      'membership_id', membership.id
    );
  end if;

  if membership.status <> 'active'::public.membership_status then
    raise exception 'Only an Active membership can begin a new Break';
  end if;

  current_month := date_trunc('month', current_date)::date;
  -- Billing is disabled: approve a membership break immediately without changing financial history.

  update public.class_memberships
  set
    status = 'break_1'::public.membership_status,
    break_count = 1,
    break_last_processed_month = current_month,
    updated_at = now()
  where id = membership.id;

  -- membership_status_change is the sole history writer for this transition.

  effective_date := current_date;
  activation := 'immediate';

  update public.membership_break_requests
  set
    status = 'approved',
    reviewed_by = auth.uid(),
    reviewed_at = now(),
    rejection_reason = null,
    effective_from = effective_date,
    activation_type = activation,
    updated_at = now()
  where id = target_request_id;

  return jsonb_build_object(
    'success', true,
    'decision', 'approved',
    'activation_type', activation,
    'effective_from', effective_date,
    'membership_id', membership.id,
    'current_month_paid', false
  );
end;
$function$
;
CREATE OR REPLACE FUNCTION public.claim_next_email()
 RETURNS TABLE(email_id uuid, recipient_email text, email_type text, subject text, template_data jsonb, reference_type text, reference_id uuid, attempts integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$

declare

  target_id uuid;

begin

  -- Do not deliver old queued notifications to unclaimed identities. Preserve
  -- explicit verification/setup mail, whose recipient_user_id is deliberately NULL.
  update public.email_outbox e set status='cancelled',next_attempt_at=null,
    last_error='Recipient account is not linked',updated_at=now()
  where not finance_disabled_private.is_financial_message(to_jsonb(e)) and e.status in ('pending','failed') and e.recipient_user_id is not null
    and exists(select 1 from public.profiles p where p.id=e.recipient_user_id and p.auth_user_id is null);

  /*
   * =====================================================
   * RECOVER STALE PROCESSING EMAILS
   * =====================================================
   *
   * If the worker crashes after claiming an email,
   * the message would otherwise remain "processing"
   * forever.
   *
   * After 15 minutes we consider that claim abandoned.
   */

  update public.email_outbox as e

  set
    status =
      'failed',

    failed_at =
      now(),

    last_error =
      case

        when nullif(
          trim(
            e.last_error
          ),
          ''
        ) is null
        then
          'Email worker claim timed out before completion'

        else
          e.last_error

      end,

    next_attempt_at =
      now(),

    updated_at =
      now()

  where
    not finance_disabled_private.is_financial_message(to_jsonb(e)) and e.status =
      'processing'

    and e.last_attempt_at
      is not null

    and e.last_attempt_at <
      now() - interval '15 minutes'

    and e.attempts <
      e.max_attempts;


  /*
   * If a stale processing email has already consumed
   * every permitted attempt, mark it permanently failed.
   */

  update public.email_outbox as e

  set
    status =
      'failed',

    failed_at =
      coalesce(
        e.failed_at,
        now()
      ),

    next_attempt_at =
      null,

    last_error =
      case

        when nullif(
          trim(
            e.last_error
          ),
          ''
        ) is null
        then
          'Email worker claim timed out and maximum attempts were reached'

        else
          e.last_error

      end,

    updated_at =
      now()

  where
    not finance_disabled_private.is_financial_message(to_jsonb(e)) and e.status =
      'processing'

    and e.last_attempt_at
      is not null

    and e.last_attempt_at <
      now() - interval '15 minutes'

    and e.attempts >=
      e.max_attempts;


  /*
   * =====================================================
   * CLAIM NEXT EMAIL
   * =====================================================
   */

  select
    e.id

  into
    target_id

  from public.email_outbox as e

  where
    not finance_disabled_private.is_financial_message(to_jsonb(e)) and e.status in (
      'pending',
      'failed'
    )

    and e.attempts <
      e.max_attempts

    and (
      e.next_attempt_at is null
      or e.next_attempt_at <= now()
    )


    and (e.recipient_user_id is null or not exists(
      select 1 from public.profiles p where p.id=e.recipient_user_id and p.auth_user_id is null))
  order by
    e.created_at asc

  for update skip locked

  limit 1;


  /*
   * Queue empty.
   */

  if target_id is null then
    return;
  end if;


  /*
   * =====================================================
   * MARK CLAIMED
   * =====================================================
   */

  update public.email_outbox as e

  set
    status =
      'processing',

    attempts =
      e.attempts + 1,

    last_attempt_at =
      now(),

    next_attempt_at =
      null,

    failed_at =
      null,

    updated_at =
      now()

  where e.id =
    target_id;


  /*
   * =====================================================
   * RETURN EMAIL TO WORKER
   * =====================================================
   */

  return query

  select
    e.id,
    e.recipient_email,
    e.email_type,
    e.subject,
    e.template_data,
    e.reference_type,
    e.reference_id,
    e.attempts

  from public.email_outbox as e

  where e.id =
    target_id;

end;

$function$
;
notify pgrst,'reload schema';
commit;
