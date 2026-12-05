window.DEARLY = {
  name: 'Dearly',
  tagline: 'Everything about the one you love.',
  supabaseUrl: '',
  supabaseKey: '',
  supabaseModule: 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm',
  get live() {
    return Boolean(this.supabaseUrl && this.supabaseKey);
  },
};
