-- Green GSM is offered as a ride app in the report, trip-sharing and admin forms.
-- Kept in its own migration: a new enum value cannot be used in the transaction that adds it.
alter type public.platform add value if not exists 'green_gsm' before 'other';
