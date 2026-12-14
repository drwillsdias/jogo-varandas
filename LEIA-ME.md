# Condomínio em Dia: jogo do Residencial Varandas do Tocantins

Um jogo para os moradores aprenderem o regimento interno brincando. Ele tem:
- o plantão por fases;
- o quiz;
- as missões reais com foto;
- o ranking mensal por apartamento.

É um site estático, sem etapa de compilação: `index.html`, `config.js`, `nuvem.js` e `vendor/supabase.js`.

## Configuração (uma vez só)

### 1. Supabase
1. Use um projeto novo ou um já existente. As tabelas do jogo têm o prefixo `varandas_` e a pasta de fotos se chama `varandas-fotos`.
2. No **SQL Editor**, cole todo o `supabase.sql` e clique em **Run**. Pode rodar de novo sem problema.
   - Ele recria o gatilho `ao_criar_usuario` para que as contas do condomínio não ganhem perfil em outros sistemas do projeto.
3. Configure o envio de e-mails em **Authentication → Emails → SMTP Settings**.
   - O e-mail padrão do Supabase só entrega para membros da equipe do projeto e manda pouquíssimas mensagens por hora.
   - Use um SMTP próprio, por exemplo Resend ou Brevo, que têm plano grátis.
4. Mostre o código no e-mail: em **Authentication → Emails → Templates**, nos modelos **Magic Link** e **Confirm signup**, acrescente `{{ .Token }}`. Não tire o link que já existe.
5. Entre uma vez no jogo com o seu e-mail.
6. Rode a última linha do `supabase.sql`, sem o `--` do início e com o seu e-mail, para virar síndico.
7. Abra **Project Settings → API** e copie a **Project URL** e a chave **anon** (ou **publishable**) para o `config.js`.
   Nunca use a chave `service_role` ou `secret`.

### 2. Vercel
1. Clique em **Add New → Project** e importe este repositório.
2. Clique em **Deploy**. Não precisa configurar nada.
3. Cada alteração enviada ao GitHub vai para o ar sozinha.

## Uso
- **Moradores:** abrem o link, informam apartamento e apelido e já podem jogar. Para os pontos valerem, entram com o e-mail, usando o código que chega na caixa de entrada.
  - Mesmo e-mail é a mesma conta, em qualquer aparelho.
  - O ranking é por apartamento e soma todos os moradores confirmados.
- **Síndico:** entra com o próprio e-mail. Na aba **Missões**, o painel mostra:
  - os moradores para confirmar, com o e-mail de cada um;
  - as fotos enviadas para aprovar.
  Só apartamentos confirmados aparecem no ranking. Se alguém trocar de apartamento, volta a aguardar confirmação.

Observações:
- As fotos ficam num bucket público, com nomes impossíveis de adivinhar.
