// Camada de dados do jogo (Supabase). Sem config.js preenchido, o jogo roda só no aparelho.
// Contas próprias do jogo (apartamento + apelido + senha), via funções varandas_* no banco.
window.Nuvem = (() => {
  const C = window.CONFIG || {};
  if (!C.supabaseUrl || !C.supabaseKey || !window.supabase) return null;
  const sb = window.supabase.createClient(C.supabaseUrl, C.supabaseKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const rpc = async (nome, args) => {
    const { data, error } = await sb.rpc('varandas_' + nome, args);
    if (error) { const e = new Error(error.message); e.codigo = (error.message || '').trim(); throw e; }
    return data;
  };
  return {
    cadastrar: (apto, apelido, senha) => rpc('cadastrar', { p_apto: apto, p_apelido: apelido, p_senha: senha }),
    entrar: (apto, apelido, senha) => rpc('entrar', { p_apto: apto, p_apelido: apelido, p_senha: senha }),
    sair: t => rpc('sair', { p_token: t }),
    eu: (t, mes) => rpc('eu', { p_token: t, p_mes: mes }),
    salvar: (t, mes, dados) => rpc('salvar', { p_token: t, p_mes: mes, p_dados: dados }),
    ranking: mes => rpc('ranking', { p_mes: mes }),
    enviarFoto: (t, mes, missao, dia, img) => rpc('enviar_foto', { p_token: t, p_mes: mes, p_missao: missao, p_dia: dia, p_img: img }),
    foto: (t, id) => rpc('foto', { p_token: t, p_id: id }),
    adminJogadores: t => rpc('admin_jogadores', { p_token: t }),
    adminStatus: (t, id, st) => rpc('admin_status', { p_token: t, p_id: id, p_status: st }),
    adminSenha: (t, id, nova) => rpc('admin_senha', { p_token: t, p_id: id, p_nova: nova }),
    adminFotos: t => rpc('admin_fotos', { p_token: t }),
    adminAprovar: (t, id, st, pts) => rpc('admin_aprovar', { p_token: t, p_id: id, p_status: st, p_pts: pts })
  };
})();
