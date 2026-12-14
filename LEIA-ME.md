# Condomínio em Dia: jogo do Residencial Varandas do Tocantins

Um jogo para os moradores aprenderem o regimento interno brincando. Ele tem:
- o plantão por fases;
- o quiz;
- as missões reais com foto;
- o ranking mensal por apartamento.

É um site estático, sem etapa de compilação: `index.html`, `config.js`, `nuvem.js` e `vendor/supabase.js`.

## Configuração (uma vez só)

### 1. Supabase
1. Use um projeto novo ou um já existente: as tabelas do jogo têm o prefixo `varandas_` e a pasta de fotos se chama `varandas-fotos`.
2. No **SQL Editor**, cole todo o conteúdo de `supabase.sql` e clique em **Run**.
3. Ligue o acesso sem cadastro dos moradores: em **Authentication → Sign In / Providers**, ative **Allow anonymous sign-ins** e salve.
4. Crie o seu usuário de síndico: em **Authentication → Users → Add user**, informe e-mail e senha e marque **Auto Confirm User**.
5. Libere esse usuário como síndico: no **SQL Editor**, rode a última linha do `supabase.sql`, sem o `--` do início e com o seu e-mail.
6. Abra **Project Settings → API** e copie a **Project URL** e a chave **anon** (ou **publishable**) para o arquivo `config.js`.
   Nunca use a chave `service_role` ou `secret`.

### 2. Vercel
1. Clique em **Add New → Project** e importe este repositório.
2. Clique em **Deploy**. Não precisa configurar nada.
3. Cada alteração enviada ao GitHub vai para o ar sozinha.

## Uso
- **Moradores:** abrem o link, informam o apartamento e o apelido e jogam.
- **Síndico:** na aba **Missões**, abra **Área do síndico** no fim da página e entre com o e-mail e a senha. As fotos enviadas aparecem para aprovar ou recusar.

Observações:
- Os pontos ficam ligados ao navegador do aparelho. Se o morador limpar os dados do navegador ou trocar de celular, começa uma nova linha no ranking.
- As fotos ficam num bucket público, com nomes impossíveis de adivinhar.
