/// Put your Supabase project values here (Project Settings -> API),
/// or pass them at run time:
/// flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
class Env {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://aqvsidognyaeeogdbvnb.supabase.co',
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_w1sFyKdfdgRPUVlXDhYR3A_hn3ckHtk',
  );
}


