import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/widgets/player_name_tooltip.dart';
import 'dart:math';
import 'package:opengoalz/postgresql_requests.dart';

class PlayerNotesDialogBox extends StatefulWidget {
  final Player player;
  const PlayerNotesDialogBox({super.key, required this.player});
  @override
  _PlayerNotesDialogBoxState createState() => _PlayerNotesDialogBoxState();
}

class _PlayerNotesDialogBoxState extends State<PlayerNotesDialogBox> {
  final TextEditingController _smallNotesController = TextEditingController();
  final TextEditingController _largeNotesController = TextEditingController();
  final TextEditingController _userNotesController = TextEditingController();
  late String _smallNotes;
  String? _smallNotesErrorMessage;
  late bool _isSmallNotesValid;

  /// Notes of the club: changed by its manager
  bool get _isManager => widget.player.isPartOfClubOfCurrentUser;

  /// Note of the user who embodies the player: only shown to them
  bool get _isEmbodying => widget.player.isEmbodiedByCurrentUser;

  @override
  void initState() {
    super.initState();

    initControlers();

    _smallNotesController.addListener(() {
      setState(() {
        _smallNotesErrorMessage = _validateNotes();
      });
    });
    _largeNotesController.addListener(() {
      setState(() {});
    });
    _userNotesController.addListener(() {
      setState(() {});
    });
    _smallNotesErrorMessage = _validateNotes();
  }

  void initControlers() {
    _smallNotesController.text = widget.player.notesSmall;
    _largeNotesController.text = widget.player.notes;
    _userNotesController.text = widget.player.userNotes;
  }

  @override
  void dispose() {
    _smallNotesController.removeListener(_validateNotes);
    _smallNotesController.dispose();
    _largeNotesController.removeListener(() {});
    _largeNotesController.dispose();
    _userNotesController.dispose();
    super.dispose();
  }

  String? _validateNotes() {
    _isSmallNotesValid = false;

    // if (_smallNotesController.text.isEmpty) {
    //   _smallNotes = '';
    //   _isSmallNotesValid = true;
    //   return null; // Allow empty input as valid
    // }

    _smallNotes = _smallNotesController.text;

    // if (_smallNotes == widget.player.notesSmall) {
    //   return 'Small Notes are alrea is already ${widget.player.shirtNumber}';
    // }

    if (_smallNotes.length > 6) {
      _smallNotes = '';
      return 'The Small Notes cannot exceed 6 characters';
    }

    _isSmallNotesValid = true;
    return null;
  }

  bool _isClubNotesModified() {
    return _smallNotesController.text != widget.player.notesSmall ||
        _largeNotesController.text != widget.player.notes;
  }

  bool _isNotesModified() {
    return (_isManager && _isClubNotesModified()) ||
        (_isEmbodying && _userNotesController.text != widget.player.userNotes);
  }

  void _onEnterPressed() async {
    if (_isNotesModified() && _isSmallNotesValid) {
      bool isOK = await operationInDB(context, 'UPDATE', 'players',
          data: {
            if (_isManager && _isClubNotesModified()) ...{
              'notes_small': _smallNotes,
              'notes': _largeNotesController.text,
            },
            if (_isEmbodying) 'user_notes': _userNotesController.text,
          },
          matchCriteria: {'id': widget.player.id},
          messageSuccess:
              'Successfully changed the notes ${widget.player.getPlayerNameString()}');

      if (!mounted) return;
      if (isOK) Navigator.of(context).pop();
    }
  }

  /// Note on a yellow paper
  Widget _buildLargeNote(
      TextEditingController controller, String label, bool canEdit) {
    return Container(
      padding: EdgeInsets.all(6.0),
      decoration: BoxDecoration(
        color: Colors.yellow[200],
        borderRadius: BorderRadius.circular(12.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 4.0,
            offset: Offset(2, 2),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        readOnly: !canEdit,
        maxLines: null,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: Colors.black54),
          border: InputBorder.none,
        ),
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.black,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return AlertDialog(
          title: Row(
            children: [
              PlayerNameTooltip(player: widget.player),
              Spacer(),
              Text('Notes'),
            ],
          ),
          content: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth,
                minWidth: min(constraints.maxWidth * 0.8, maxWidth * 0.8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isManager || !_isEmbodying) ...[
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.0),
                        side: BorderSide(
                            color:
                                _isSmallNotesValid ? Colors.green : Colors.red,
                            width: 2.0),
                      ),
                      leading: Icon(
                        iconNotesSmall,
                        color: _isSmallNotesValid ? Colors.green : Colors.red,
                      ),
                      title: TextFormField(
                        controller: _smallNotesController,
                        readOnly: !_isManager,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Small Notes (6 characters max)',
                          border: OutlineInputBorder(),
                          errorText: _smallNotesErrorMessage,
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: _isSmallNotesValid
                                  ? Colors.green
                                  : Colors
                                      .red, // Change border color based on validation
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: _isSmallNotesValid
                                  ? Colors.green
                                  : Colors
                                      .red, // Change border color based on validation
                            ),
                          ),
                        ),
                        onFieldSubmitted: (value) => _onEnterPressed(),
                      ),
                    ),
                    formSpacer6,
                    _buildLargeNote(
                        _largeNotesController, 'Notes of the club', _isManager),
                  ],
                  if (_isManager && _isEmbodying) formSpacer6,
                  if (_isEmbodying)
                    _buildLargeNote(_userNotesController, 'My note', true),
                ],
              ),
            ),
          ),
          actions: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: persoCancelRow(),
                ),
                if (_isNotesModified())
                  TextButton(
                    onPressed: () {
                      initControlers();
                    },
                    child: Row(
                      children: [
                        Icon(Icons.delete, color: Colors.red),
                        formSpacer3,
                        Text('Reset'),
                      ],
                    ),
                  ),
                if (_isNotesModified())
                  if (_isSmallNotesValid)
                    TextButton(
                      onPressed: _onEnterPressed,
                      child: Row(
                        children: [
                          Icon(iconSuccessfulOperation, color: Colors.green),
                          formSpacer3,
                          Text('Update notes on '),
                          PlayerNameTooltip(
                            player: widget.player,
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ],
        );
      },
    );
  }
}
