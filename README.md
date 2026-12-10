# Racha Manager (Flutter + Supabase)

Aplicativo mobile em Flutter (Android e iOS) para gestão de partidas de futebol/racha integrado ao Supabase (`supabase_flutter`), utilizando **Riverpod** para estado e **GoRouter** para navegação.

## Funcionalidades Implementadas

- **Autenticação & Controle de Acesso (`AuthScreen`, `BlockedAccountScreen`)**:
  - Login e cadastro por e-mail/senha via Supabase Auth.
  - Carregamento automático do perfil na tabela `users`.
  - Bloqueio imediato de acesso caso `ativo == false`.
- **Home / Próximas Partidas (`HomeScreen`)**:
  - Stream em tempo real da tabela `partidas` ordenada por `data_hora`.
  - Exibição de local, data/hora, valor avulso, vagas e badge de status.
  - Botão flutuante `+` visível apenas para usuários com `role == 'admin'` para criar novas partidas.
- **Tela da Partida em Tempo Real (`PartidaDetailScreen`)**:
  - Stream Realtime na tabela `inscricoes` filtrada por `partida_id` e ordenada por `created_at ASC`.
  - Cabeçalho dinâmico (`X / Y Confirmados`), local, horário, valor e status.
  - Switch exclusivo para `admin` alternar o status entre `aberta` e `fechada`.
  - Listas separadas e numeradas de **Confirmados** e **Fila de Espera**.
  - Ações quando `status == 'aberta'`: **Eu Vou** (`inscrever_participante`) e **Adicionar Convidado** via Bottom Sheet.
  - Ícone de lixeira visível exclusivamente para `admin`, com `AlertDialog` perguntando entre **Remover e Promover**, **Apenas Remover** e **Cancelar** (`admin_remover_participante`).
  - Mensagens amigáveis em português (`SnackBar`) para exceções das RPCs.

## Configuração

1. Gere os arquivos nativos de Android/iOS (caso ainda não existam nesta máquina com Flutter instalado):
   ```bash
   flutter create --platforms=android,ios .
   flutter pub get
   ```

2. Configure as credenciais do Supabase usando **`.env`** ou **`--dart-define`**:

   **Opção A — Arquivo `.env`:**
   Edite o arquivo `.env` na raiz do projeto (use `.env.example` como modelo):
   ```env
   SUPABASE_URL=https://seu-projeto.supabase.co
   SUPABASE_ANON_KEY=sua-anon-key
   ```
   E execute:
   ```bash
   flutter run
   ```

   **Opção B — `--dart-define`:**
   ```bash
   flutter run \
     --dart-define=SUPABASE_URL=https://seu-projeto.supabase.co \
     --dart-define=SUPABASE_ANON_KEY=sua-anon-key
   ```

3. **Assinatura das RPCs no Supabase**:
   Verifique em `lib/core/constants/supabase_constants.dart` se o nome do parâmetro de nome do convidado na RPC `inscrever_participante` corresponde à sua função SQL (`p_nome_participante` por padrão).

## Testes

```bash
flutter test
```

## Build na Nuvem (GitHub Actions)

O workflow [.github/workflows/android-ci.yml](.github/workflows/android-ci.yml) executa automaticamente `flutter analyze`, `flutter test` e gera o arquivo `app-release.apk`.

1. Crie um repositório no GitHub e envie o projeto (`git init`, `git add .`, `git commit`, `git push`).
2. No repositório do GitHub, acesse **Settings > Secrets and variables > Actions** e adicione dois **Repository secrets**:
   - `SUPABASE_URL`: `https://vfkmfdlqywnkcvkgswvk.supabase.co`
   - `SUPABASE_ANON_KEY`: sua chave publishable/anon do Supabase (`sb_publishable_...`)
3. Rode o workflow em **Actions > Flutter CI & Android APK > Run workflow** (ou faça um `push` na branch `main`).
4. Ao finalizar, baixe o artefato **`racha-manager-android-apk`** na página da execução e instale o `app-release.apk` no Android.

