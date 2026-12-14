// Camada de dados do jogo (Supabase). Sem config.js preenchido, o jogo roda só no aparelho.
window.Nuvem = (() => {
  const C = window.CONFIG || {};
  if (!C.supabaseUrl || !C.supabaseKey || !window.supabase) return null;
  const sb = window.supabase.createClient(C.supabaseUrl, C.supabaseKey);
  let uid = null;
  const ok = ({ data, error }) => { if (error) throw error; return data; };
  return {
    async entrar() {
      let { data: { session } } = await sb.auth.getSession();
      if (!session) { ok(await sb.auth.signInAnonymously()); ({ data: { session } } = await sb.auth.getSession()); }
      uid = session.user.id;
      let dono = false;
      try { dono = !!ok(await sb.rpc('sou_admin')); } catch (e) {}
      return { uid, dono, email: session.user.is_anonymous ? null : session.user.email };
    },
    async scores(mes) {
      return ok(await sb.from('scores').select('id,dados').eq('mes', mes)).map(r => ({ ...r.dados, id: r.id }));
    },
    async salvar(d) {
      ok(await sb.from('scores').upsert({ id: uid, mes: d.mes, dados: d, atualizado: new Date().toISOString() }));
    },
    async aprov() {
      const o = {};
      ok(await sb.from('aprov').select('id,dados')).forEach(r => { o[r.id] = r.dados; });
      return o;
    },
    async aprovar(id, a) { ok(await sb.from('aprov').upsert({ id, mes: a.mes, dados: a })); },
    async foto(blob) {
      const p = uid + '/' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8) + '.jpg';
      ok(await sb.storage.from('fotos').upload(p, blob, { contentType: blob.type || 'image/jpeg' }));
      return p;
    },
    fotoUrl(p) { return sb.storage.from('fotos').getPublicUrl(p).data.publicUrl; },
    async loginSindico(email, senha) { ok(await sb.auth.signInWithPassword({ email, password: senha })); },
    async sair() { await sb.auth.signOut(); }
  };
})();
