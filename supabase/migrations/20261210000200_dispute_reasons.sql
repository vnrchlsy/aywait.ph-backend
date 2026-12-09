-- Dispute reasons offered on the public dispute form. Kept in its own migration:
-- new enum values cannot be used in the transaction that adds them.
-- Existing values stay: wrong_plate (offered), false_report (legacy), other (legacy).
alter type public.review_reason add value if not exists 'new_owner';
alter type public.review_reason add value if not exists 'borrowed_vehicle';
alter type public.review_reason add value if not exists 'cleared_by_platform';
alter type public.review_reason add value if not exists 'unredacted_pii';
