CREATE EXTENSION IF NOT EXISTS pg_cron;

CREATE OR REPLACE FUNCTION public.generate_daily_profits()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  INSERT INTO public.investor_profit_history (investor_id, profit_amount, profit_date, cumulative_profit)
  SELECT i.id, i.daily_profit, d::date,
         COALESCE(i.total_accumulated_profit,0) + i.daily_profit * ((d::date - i.subscription_start_date::date) + 1)
  FROM public.investors i
  CROSS JOIN LATERAL generate_series(
    i.subscription_start_date::date,
    LEAST(CURRENT_DATE, i.subscription_start_date::date + GREATEST(i.subscription_duration_days,1) - 1),
    interval '1 day') d
  WHERE i.is_active = true AND i.daily_profit > 0
    AND NOT EXISTS (SELECT 1 FROM public.investor_profit_history h
                    WHERE h.investor_id = i.id AND h.profit_date::date = d::date);
END $$;

REVOKE EXECUTE ON FUNCTION public.generate_daily_profits() FROM public, anon, authenticated;

SELECT public.generate_daily_profits();

SELECT cron.schedule('daily-investor-profits', '5 21 * * *', 'SELECT public.generate_daily_profits();');