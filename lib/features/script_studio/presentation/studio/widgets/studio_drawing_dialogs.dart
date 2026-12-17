part of '../studio_dialog.dart';

Future<StudioAsset?> _chooseApprovedDrawing(
  BuildContext context,
  List<StudioAsset> values,
) => showDialog<StudioAsset>(
  context: context,
  builder: (context) => AppDialog.alert(
    title: AppText(context.l10n.chooseApprovedDrawing),
    content: SizedBox(
      width: 520,
      height: 420,
      child: values.isEmpty
          ? AppText(context.l10n.noApprovedDrawingsYet)
          : ListView.builder(
              itemCount: values.length,
              itemBuilder: (context, i) {
                final a = values[i];
                return ListTile(
                  leading: SizedBox(
                    width: 48,
                    height: 48,
                    child: AppImage.svgString(a.svg),
                  ),
                  title: StudioElementName(a.element),
                  subtitle: AppText(
                    context.localizeMessage(a.element.category),
                  ),
                  onTap: () => Navigator.pop(context, a),
                );
              },
            ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context),
        child: AppText(context.l10n.close),
      ),
    ],
  ),
);

Future<String?> _requestDrawingChange(BuildContext context) {
  var input = '';
  return showDialog<String>(
    context: context,
    builder: (context) => AppDialog.alert(
      title: AppText(context.l10n.redrawElement),
      content: AppTextField(
        onChanged: (value) => input = value,
        maxLength: 1000,
        minLines: 2,
        maxLines: 5,
        decoration: InputDecoration(
          labelText: context.l10n.describeDrawingChange,
        ),
      ),
      actions: [
        AppButton.text(
          onPressed: () => Navigator.pop(context),
          child: AppText(context.l10n.cancel),
        ),
        AppButton.primary(
          onPressed: () => Navigator.pop(context, input),
          child: AppText(context.l10n.generateRevisedDrawing),
        ),
      ],
    ),
  );
}

Future<bool?> _confirmPlanReplacement(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (context) => AppDialog.alert(
    title: AppText(context.l10n.replaceDraftPlan),
    content: AppText(
      context
          .l10n
          .newPlanReplacesDraftScenesAfterSuccessfulGenerationApprovedLibraryDrawingsProject,
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context, false),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primary(
        onPressed: () => Navigator.pop(context, true),
        child: AppText(context.l10n.createNewPlan),
      ),
    ],
  ),
);
