# Racha Manager (Flutter + Supabase)

Aplicativo mobile em Flutter (Android e iOS), responsivo em celulares e tablets, para gestão de partidas de futebol/racha integrado ao Supabase (`supabase_flutter`), utilizando **Riverpod** para estado e **GoRouter** para navegação.

## Funcionalidades Implementadas

- **Autenticação & Controle de Acesso (`AuthScreen`, `BlockedAccountScreen`)**:
  - Login e cadastro por e-mail/senha via Supabase Auth.
  - Seleção obrigatória da posição em campo no cadastro.
  - Carregamento automático do perfil na tabela `users`.
  - Bloqueio imediato de acesso caso `ativo == false`.
- **Perfil do Jogador (`ProfileScreen`)**:
  - Atualização da posição, clube do coração e foto de perfil.
  - Fotos armazenadas no bucket público `profile-photos` do Supabase Storage.
- **Home / Próximas Partidas (`HomeScreen`)**:
  - Stream em tempo real da tabela `partidas` ordenada por `data_hora`.
  - Exibição de local, data/hora, valor avulso, vagas e badge de status.
  - Botão flutuante `+` visível apenas para usuários com `role == 'admin'` para criar novas partidas.
  - Layout adaptável para celulares e tablets.
- **Tela da Partida em Tempo Real (`PartidaDetailScreen`)**:
  - Stream Realtime na tabela `inscricoes` filtrada por `partida_id` e ordenada por `created_at ASC`.
  - Cabeçalho dinâmico (`X / Y Confirmados`), local, horário, valor e status.
  - Switch exclusivo para `admin` alternar o status entre `aberta` e `fechada`.
  - Listas separadas e numeradas de **Confirmados** e **Fila de Espera**.
  - Ações quando `status == 'aberta'`: **Eu Vou** (`inscrever_participante`) e **Adicionar Convidado** via Bottom Sheet.
  - Ícone de lixeira visível exclusivamente para `admin`, com `AlertDialog` perguntando entre **Remover e Promover**, **Apenas Remover** e **Cancelar** (`admin_remover_participante`).
  - Mensagens amigáveis em português (`SnackBar`) para exceções das RPCs.
- **Sorteio de Times**:
  - Administradores podem avaliar os confirmados de 1 a 5 em cada sorteio e escolher de 2 a 4 times.
  - O sorteio equilibra nível técnico e distribui posições; o resultado é temporário e não fica salvo na partida.
  - A posição de convidados é informada ao adicioná-los.
- **Estatísticas e temporada**:
  - Após finalizar a partida, o administrador registra presença, gols e assistências de cada confirmado.
  - Jogadores presentes avaliam os demais de 1 a 10; as notas individuais ficam privadas e o app mostra somente as médias.
  - A tela de estatísticas apresenta rankings de artilharia, assistências e notas, além do histórico anual.
- **Aviso de ausência**:
  - Mensalistas inscritos podem informar que não irão, selecionando Trabalho, Pessoal/Família, Outro motivo ou Sem motivo.
  - A vaga é liberada e o próximo da fila é promovido quando houver uma vaga confirmada.
  - O motivo fica visível somente ao próprio mensalista e aos administradores; o mensalista pode atualizar o motivo ou retomar a inscrição.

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

4. **Campos e armazenamento do perfil**:
   Execute a migration `supabase/migrations/20261211094500_add_player_profile_fields.sql` no SQL Editor do Supabase. Ela adiciona os campos de posição e clube favorito, as permissões para atualização do próprio perfil e o bucket público de fotos. As fotos do bucket público podem ser acessadas por qualquer pessoa que tenha o URL.

5. **Posição dos convidados**:
   Execute também `supabase/migrations/20261211103000_add_guest_positions_and_draw_rpc.sql`. A nova RPC chama `inscrever_participante` existente para manter suas validações de partida, vagas e limite de convidados, e registra a posição selecionada.

6. **Estatísticas, avaliações e ausências**:
   Execute `supabase/migrations/20261211120000_add_match_statistics_attendance.sql` depois das migrations anteriores. Ela cria as tabelas e RPCs para presença, lançamento de estatísticas, avaliações pós-jogo e consulta dos rankings/histórico.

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

