# Condomínio em Dia: jogo do Residencial Varandas do Tocantins

Um jogo para os moradores aprenderem o regimento interno brincando. Ele tem:
- o plantão por fases;
- o quiz;
- as missões reais com foto;
- o ranking mensal por apartamento.

É um site estático, sem etapa de compilação: `index.html`, `config.js`, `nuvem.js` e `vendor/supabase.js`.

## Configuração (uma vez só)

### 1. Supabase
O jogo tem contas próprias (apartamento + apelido + senha) guardadas em tabelas com o prefixo `varandas_`. Ele **não usa** o Authentication do Supabase: não precisa de e-mail nem de SMTP e não mexe nas configurações de outros sistemas do mesmo projeto.

1. No **SQL Editor**, cole todo o `supabase.sql` e clique em **Run**. Pode rodar de novo sem perder dados.
2. Abra o site e crie a sua conta (apartamento, apelido e senha).
3. Rode a última linha do `supabase.sql` com o seu apartamento e o seu apelido, sem o `--` do início. Ela te torna síndico.
4. Abra **Project Settings → API** e copie a **Project URL** e a chave **anon** (ou **publishable**) para o `config.js`.
   Nunca use a chave `service_role` ou `secret`.

### 2. Vercel
1. Clique em **Add New → Project** e importe este repositório.
2. Clique em **Deploy**. Não precisa configurar nada.
3. Cada alteração enviada ao GitHub vai para o ar sozinha.

## Uso
- **Moradores:** criam uma conta com apartamento, apelido e senha. A família toda pode jogar, cada um com o seu apelido. O mesmo apelido não se repete no mesmo apartamento. A conta funciona em qualquer aparelho.
- **Ranking:** é pela média do apartamento, contando os moradores confirmados que jogaram no mês. Cadastrar mais gente não aumenta a pontuação.
- **Síndico:** entra com a própria conta. Na aba **Missões**, o painel mostra:
  - as contas para confirmar ou recusar;
  - o botão **Nova senha**, para quem esqueceu a senha;
  - as fotos das missões para aprovar.
- **Segurança:** as senhas são guardadas criptografadas. Depois de 8 tentativas erradas, a conta fica bloqueada por 15 minutos.

Observações:
- As fotos ficam no banco e só o próprio morador e o síndico conseguem vê-las.
