import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/di/injection_container.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/entities/music_dl.dart';
import '../../blocs/music_dl_bloc.dart';
import '../../widgets/braille_spinner.dart';
import '../../widgets/service_scaffold.dart';
import '../../widgets/tui_dialog.dart';
import '../../widgets/tui_input_field.dart';
import '../../widgets/tui_progress_bar.dart';
import '../../widgets/tui_toast.dart';
import 'job_details_page.dart';

class SyncthingPage extends StatelessWidget {
  const SyncthingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<MusicDlBloc>()..add(const MusicDlStarted()),
      child: const _SyncthingView(),
    );
  }
}

class _SyncthingView extends StatefulWidget {
  const _SyncthingView();

  @override
  State<_SyncthingView> createState() => _SyncthingViewState();
}

class _SyncthingViewState extends State<_SyncthingView> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _artistController = TextEditingController();
  final TextEditingController _albumController = TextEditingController();
  final TextEditingController _folderController = TextEditingController();

  @override
  void dispose() {
    _urlController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    _folderController.dispose();
    super.dispose();
  }

  Future<void> _pasteUrl() async {
    final data = await Clipboard.getData('text/plain');
    final text = data?.text?.trim();
    if (text == null || text.isEmpty || !mounted) return;
    _urlController.text = text;
    context.read<MusicDlBloc>().add(MusicDlUrlChanged(text));
  }

  void _syncDrafts(MusicDlState state) {
    final artist = state.draftArtist ?? '';
    final album = state.draftAlbum ?? '';
    final folder = state.draftFolder ?? '';
    if (_artistController.text != artist) _artistController.text = artist;
    if (_albumController.text != album) _albumController.text = album;
    if (_folderController.text != folder) _folderController.text = folder;
  }

  @override
  Widget build(BuildContext context) {
    return ServiceScaffold(
      serviceName: 'Syncthing',
      title: 'MUSIC_DL',
      themeColor: AppColors.syncthing,
      body: BlocListener<MusicDlBloc, MusicDlState>(
        listenWhen:
            (previous, current) =>
                previous.draftArtist != current.draftArtist ||
                previous.draftAlbum != current.draftAlbum ||
                previous.draftFolder != current.draftFolder,
        listener: (context, state) => _syncDrafts(state),
        child: BlocConsumer<MusicDlBloc, MusicDlState>(
          listenWhen:
              (previous, current) =>
                  previous.notice != current.notice ||
                  previous.error != current.error,
          listener: (context, state) {
            final message = state.error ?? state.notice;
            if (message == null || message.isEmpty) {
              TuiToast.hide();
              return;
            }
            TuiToast.show(
              context,
              message,
              kind:
                  state.error != null
                      ? TuiToastKind.error
                      : TuiToastKind.success,
            );
          },
          builder: (context, state) {
            if (state.loading && state.folders.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            final detected = state.inspection?.kind;
            final mode = state.downloadKind ?? detected;
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                TuiInputField(
                  label: 'YouTube URL',
                  controller: _urlController,
                  hintText: 'https://music.youtube.com/...',
                  textInputAction: TextInputAction.done,
                  onChanged:
                      (value) => context.read<MusicDlBloc>().add(
                        MusicDlUrlChanged(value),
                      ),
                  onSubmitted: (_) {
                    if (!state.canDownload) return;
                    context.read<MusicDlBloc>().add(
                      const MusicDlUrlSubmitted(),
                    );
                  },
                  suffixIcon: IconButton(
                    tooltip: 'Colar',
                    onPressed: _pasteUrl,
                    icon: const Icon(
                      Icons.paste,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                if (state.inspecting) ...[
                  const SizedBox(height: AppSpacing.md),
                  const Row(
                    children: [
                      BrailleSpinner(fontSize: 16, color: AppColors.syncthing),
                      SizedBox(width: AppSpacing.sm),
                      Text('Detectando...'),
                    ],
                  ),
                ],
                if (detected == 'album' || detected == 'playlist') ...[
                  const SizedBox(height: AppSpacing.md),
                  _KindSelector(mode: mode ?? 'playlist'),
                  const SizedBox(height: AppSpacing.md),
                  if (mode == 'album')
                    _AlbumCard(
                      inspection: state.inspection!,
                      artistController: _artistController,
                      albumController: _albumController,
                    )
                  else
                    _DetectedPlaylistCard(
                      inspection: state.inspection!,
                      folderController: _folderController,
                      folder: state.draftFolder ?? '',
                    ),
                ] else if (detected == 'video') ...[
                  const SizedBox(height: AppSpacing.md),
                  if ((state.inspection?.title ?? '').trim().isNotEmpty)
                    Text(
                      state.inspection!.title!,
                      style: AppTypography.cardTitle,
                    ),
                ],
                if (state.inspection != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TuiDialogButton(
                      label:
                          state.submitting
                              ? 'Enviando'
                              : state.hasActiveJobForUrl
                              ? 'Baixando'
                              : 'Baixar',
                      isPrimary: true,
                      color:
                          state.canDownload
                              ? AppColors.syncthing
                              : AppColors.textMuted,
                      onPressed:
                          state.canDownload
                              ? () => context.read<MusicDlBloc>().add(
                                const MusicDlUrlSubmitted(),
                              )
                              : () {},
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text('// JOBS', style: AppTypography.sectionHeader),
                const SizedBox(height: AppSpacing.sm),
                if (state.jobs.isEmpty)
                  Text(
                    'Nenhum download ainda.',
                    style: AppTypography.moduleSublabel,
                  ),
                ...state.jobs.map((job) => _JobTile(job: job)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  final MusicDlInspection inspection;
  final TextEditingController artistController;
  final TextEditingController albumController;

  const _AlbumCard({
    required this.inspection,
    required this.artistController,
    required this.albumController,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '// ÁLBUM · ${inspection.trackCount ?? 0} FAIXAS',
          style: AppTypography.sectionHeader,
        ),
        const SizedBox(height: AppSpacing.sm),
        TuiInputField(
          label: 'Artista',
          controller: artistController,
          onChanged:
              (value) => context.read<MusicDlBloc>().add(
                MusicDlDraftArtistChanged(value),
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TuiInputField(
          label: 'Álbum',
          controller: albumController,
          onChanged:
              (value) => context.read<MusicDlBloc>().add(
                MusicDlDraftAlbumChanged(value),
              ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Vai para music/${artistController.text}/${albumController.text}',
          style: AppTypography.moduleSublabel,
        ),
      ],
    );
  }
}

class _KindSelector extends StatelessWidget {
  final String mode;

  const _KindSelector({required this.mode});

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<MusicDlBloc>();
    return Row(
      children: [
        TuiDialogButton(
          label: 'Álbum',
          isPrimary: mode == 'album',
          color: mode == 'album' ? AppColors.syncthing : null,
          onPressed: () => bloc.add(const MusicDlKindChanged('album')),
        ),
        const SizedBox(width: AppSpacing.sm),
        TuiDialogButton(
          label: 'Playlist',
          isPrimary: mode == 'playlist',
          color: mode == 'playlist' ? AppColors.syncthing : null,
          onPressed: () => bloc.add(const MusicDlKindChanged('playlist')),
        ),
      ],
    );
  }
}

class _DetectedPlaylistCard extends StatelessWidget {
  final MusicDlInspection inspection;
  final TextEditingController folderController;
  final String folder;

  const _DetectedPlaylistCard({
    required this.inspection,
    required this.folderController,
    required this.folder,
  });

  @override
  Widget build(BuildContext context) {
    final name = folder.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '// PLAYLIST · ${inspection.trackCount ?? 0} FAIXAS',
          style: AppTypography.sectionHeader,
        ),
        const SizedBox(height: AppSpacing.sm),
        TuiInputField(
          label: 'Pasta',
          controller: folderController,
          onChanged:
              (value) => context.read<MusicDlBloc>().add(
                MusicDlDraftFolderChanged(value),
              ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Vai para music/YouTube/$name · Album Artist: Various Artists',
          style: AppTypography.moduleSublabel,
        ),
      ],
    );
  }
}

class _JobTile extends StatelessWidget {
  final MusicDlJob job;

  const _JobTile({required this.job});

  @override
  Widget build(BuildContext context) {
    final overall = job.overallPercent;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => JobDetailsPage(job: job)),
          );
        },
        child: TuiProgressBar(
          label: job.listLabel,
          percent: (overall / 100).clamp(0.0, 1.0),
          trailing: '${overall.round()}%',
          statusDot: jobStatusDotColor(job.status),
          error: job.error,
        ),
      ),
    );
  }
}
