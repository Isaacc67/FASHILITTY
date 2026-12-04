-- Notifications are deliberately acknowledged one at a time when opened.
drop function if exists public.mark_all_notifications_read();
