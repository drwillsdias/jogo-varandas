// Camada de dados do jogo (Supabase). Sem config.js preenchido, o jogo roda só no aparelho.
// Tudo usa o prefixo varandas_ para dividir o projeto com outros jogos.
window.Nuvem = (() => {
  const C = window.CONFIG || {};
  if (!C.supabaseUrl || !C.supabaseKey || !window.supabase) return null;
  const sb = window.supabase.createClient(C.supabaseUrl, C.supabaseKey);
  let uid = null;
  const ok = ({ data, error }) => { if (error) throw error; return data; };
  return {
    // Sessão atual (login por código no e-mail). Sem sessão: só leitura do ranking.
    async entrar() {
      const { data: { session } } = await sb.auth.getSession();
      if (!session || session.user.is_anonymous) return { uid: null, dono: false, email: null };
      uid = session.user.id;
      let dono = false;
      try { dono = !!ok(await sb.rpc('varandas_sou_admin')); } catch (e) {}
      return { uid, dono, email: session.user.email };
    },
    async enviarCodigo(email) {
      ok(await sb.auth.signInWithOtp({ email, options: { shouldCreateUser: true, data: { app: 'varandas' } } }));
    },
    async confirmarCodigo(email, token) { ok(await sb.auth.verifyOtp({ email, token, type: 'email' })); },
    async sair() { await sb.auth.signOut(); },

    async morador() {
      return ok(await sb.from('varandas_moradores').select('id,apto,nick,status').eq('id', uid).maybeSingle());
    },
    async salvarMorador(apto, nick) {
      ok(await sb.from('varandas_moradores').upsert({ id: uid, apto, nick }));
    },
    async moradores() {
      const o = {};
      ok(await sb.from('varandas_moradores').select('id,apto,nick,status')).forEach(r => { o[r.id] = r; });
      return o;
    },
    async moradoresAdmin() { return ok(await sb.rpc('varandas_moradores_admin')) || []; },
    async definirStatus(id, status) { ok(await sb.rpc('varandas_definir_status', { p_id: id, p_status: status })); },

    async scores(mes) {
      return ok(await sb.from('varandas_scores').select('id,dados').eq('mes', mes)).map(r => ({ ...r.dados, id: r.id }));
    },
    async salvar(d) {
      ok(await sb.from('varandas_scores').upsert({ id: uid, mes: d.mes, dados: d, atualizado: new Date().toISOString() }));
    },
    async aprov() {
      const o = {};
      ok(await sb.from('varandas_aprov').select('id,dados')).forEach(r => { o[r.id] = r.dados; });
      return o;
    },
    async aprovar(id, a) { ok(await sb.from('varandas_aprov').upsert({ id, mes: a.mes, dados: a })); },
    async foto(blob) {
      const p = uid + '/' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8) + '.jpg';
      ok(await sb.storage.from('varandas-fotos').upload(p, blob, { contentType: blob.type || 'image/jpeg' }));
      return p;
    },
    fotoUrl(p) { return sb.storage.from('varandas-fotos').getPublicUrl(p).data.publicUrl; }
  };
})();
