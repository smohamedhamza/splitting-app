import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/estimated_budget_item.dart';
import '../models/expense.dart';
import '../models/friend.dart';
import '../models/friend_request.dart';
import '../models/group_member.dart';
import '../models/split_calculator.dart';
import '../models/split_group.dart';
import '../models/user_profile.dart';
import '../services/local_storage_service.dart';
import '../services/sync_service.dart';

class AppProvider extends ChangeNotifier {
  final LocalStorageService _storage = LocalStorageService();

  UserProfile? _profile;
  List<Friend> _friends = [];
  List<FriendRequest> _incomingRequests = [];
  List<SplitGroup> _groups = [];
  SyncConfig _syncConfig = const SyncConfig();
  bool _isLoaded = false;
  bool _isSyncing = false;
  String? _syncStatusMessage;

  UserProfile? get profile => _profile;
  List<Friend> get friends => List.unmodifiable(_friends);
  List<FriendRequest> get incomingRequests =>
      List.unmodifiable(_incomingRequests
          .where((r) => r.status == FriendRequestStatus.pending)
          .toList());
  List<SplitGroup> get groups => List.unmodifiable(_groups);
  SyncConfig get syncConfig => _syncConfig;
  bool get isLoaded => _isLoaded;
  bool get isSyncing => _isSyncing;
  String? get syncStatusMessage => _syncStatusMessage;

  static const List<int> avatarColors = [
    0xFF6366F1, // Indigo
    0xFF06B6D4, // Cyan
    0xFF10B981, // Emerald
    0xFFEC4899, // Pink
    0xFFF59E0B, // Amber
    0xFF8B5CF6, // Violet
    0xFF3B82F6, // Blue
    0xFFF43F5E, // Rose
  ];

  Future<void> loadFromStorage() async {
    _profile = await _storage.loadProfile();
    _friends = await _storage.loadFriends();
    _incomingRequests = await _storage.loadFriendRequests();
    _groups = await _storage.loadGroups();
    _syncConfig = await _storage.loadSyncConfig();
    _isLoaded = true;
    notifyListeners();
    refreshFriendRequests();
  }

  String _generateId(String prefix) {
    final r = Random().nextInt(99999).toString().padLeft(5, '0');
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$r';
  }

  String _generateInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random();
    return List.generate(6, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  Future<void> saveProfile({
    required String name,
    required String username,
    String email = '',
  }) async {
    final cleanUsername = username.trim().replaceAll('@', '');
    if (_profile == null) {
      _profile = UserProfile(
        id: _generateId('usr'),
        name: name.trim(),
        username: cleanUsername,
        email: email.trim(),
        avatarColorValue: avatarColors.first,
        createdAt: DateTime.now(),
      );
    } else {
      _profile = _profile!.copyWith(
        name: name.trim(),
        username: cleanUsername,
        email: email.trim(),
      );
    }
    await _storage.saveProfile(_profile!);
    SyncService.upsertUserProfile(_profile!, _syncConfig);
    notifyListeners();
  }

  Future<Friend> addFriend({
    required String name,
    String username = '',
    String email = '',
  }) async {
    final cleanUsername = username.trim().replaceAll('@', '');
    var resolvedName = name.trim();
    var resolvedEmail = email.trim();

    if (cleanUsername.isNotEmpty && _syncConfig.isConfigured) {
      final found =
          await SyncService.lookupUserByUsername(cleanUsername, _syncConfig);
      if (found != null) {
        if (resolvedName.isEmpty && (found['name'] ?? '').isNotEmpty) {
          resolvedName = found['name']!;
        }
        if (resolvedEmail.isEmpty && (found['email'] ?? '').isNotEmpty) {
          resolvedEmail = found['email']!;
        }
      }
    }

    final color = avatarColors[_friends.length % avatarColors.length];
    final friend = Friend(
      id: _generateId('frd'),
      name: resolvedName.isEmpty ? cleanUsername : resolvedName,
      username: cleanUsername,
      email: resolvedEmail,
      avatarColorValue: color,
      isLinked: cleanUsername.isEmpty,
      addedAt: DateTime.now(),
    );
    _friends = [..._friends, friend];
    await _storage.saveFriends(_friends);

    if (cleanUsername.isNotEmpty && _profile != null) {
      final req = FriendRequest(
        id: _generateId('req'),
        fromName: _profile!.name,
        fromUsername: _profile!.username,
        fromEmail: _profile!.email,
        toUsername: cleanUsername,
        createdAt: DateTime.now(),
      );
      await SyncService.sendFriendRequest(req, _syncConfig);
    }

    notifyListeners();
    return friend;
  }

  Future<void> refreshFriendRequests() async {
    if (_profile == null || !_syncConfig.isConfigured) return;
    final fetched = await SyncService.fetchIncomingFriendRequests(
      _profile!.username,
      _syncConfig,
    );
    if (fetched.isNotEmpty) {
      _incomingRequests = fetched;
      await _storage.saveFriendRequests(_incomingRequests);
      notifyListeners();
    }
  }

  Future<void> acceptFriendRequest(FriendRequest request) async {
    _incomingRequests = _incomingRequests
        .map((r) => r.id == request.id
            ? r.copyWith(status: FriendRequestStatus.accepted)
            : r)
        .toList();
    await _storage.saveFriendRequests(_incomingRequests);

    final alreadyFriend = _friends.any((f) =>
        f.username.toLowerCase() == request.fromUsername.toLowerCase() &&
        request.fromUsername.isNotEmpty);

    if (!alreadyFriend) {
      final color = avatarColors[_friends.length % avatarColors.length];
      _friends = [
        ..._friends,
        Friend(
          id: _generateId('frd'),
          name: request.fromName,
          username: request.fromUsername,
          email: request.fromEmail,
          avatarColorValue: color,
          isLinked: true,
          addedAt: DateTime.now(),
        ),
      ];
      await _storage.saveFriends(_friends);
    }

    notifyListeners();
    await SyncService.respondToFriendRequest(
      request.id,
      FriendRequestStatus.accepted,
      _syncConfig,
    );
  }

  Future<void> declineFriendRequest(FriendRequest request) async {
    _incomingRequests = _incomingRequests
        .map((r) => r.id == request.id
            ? r.copyWith(status: FriendRequestStatus.declined)
            : r)
        .toList();
    await _storage.saveFriendRequests(_incomingRequests);
    notifyListeners();
    await SyncService.respondToFriendRequest(
      request.id,
      FriendRequestStatus.declined,
      _syncConfig,
    );
  }

  Future<void> removeFriend(String friendId) async {
    _friends = _friends.where((f) => f.id != friendId).toList();
    await _storage.saveFriends(_friends);
    notifyListeners();
  }

  Future<SplitGroup> createGroup({
    required String name,
    String description = '',
    String emoji = '✈️',
    String currencySymbol = '₹',
    required List<GroupMember> additionalMembers,
  }) async {
    final me = _profile;
    final members = <GroupMember>[
      if (me != null)
        GroupMember(
          id: me.id,
          name: me.name,
          username: me.username,
          email: me.email,
          avatarColorValue: me.avatarColorValue,
        ),
      ...additionalMembers,
    ];

    final now = DateTime.now();
    final group = SplitGroup(
      id: _generateId('grp'),
      name: name.trim(),
      description: description.trim(),
      emoji: emoji,
      inviteCode: _generateInviteCode(),
      currencySymbol: currencySymbol,
      members: members,
      createdAt: now,
      updatedAt: now,
    );

    _groups = [group, ..._groups];
    await _storage.saveGroups(_groups);
    notifyListeners();
    _autoPushGroup(group);
    return group;
  }

  Future<void> deleteGroup(String groupId) async {
    _groups = _groups.where((g) => g.id != groupId).toList();
    await _storage.saveGroups(_groups);
    notifyListeners();
  }

  SplitGroup? getGroupById(String groupId) {
    for (final g in _groups) {
      if (g.id == groupId) return g;
    }
    return null;
  }

  Future<void> addMemberToGroup(String groupId, GroupMember member) async {
    final group = getGroupById(groupId);
    if (group == null) return;
    if (group.members.any((m) => m.id == member.id)) return;
    final updated = group.copyWith(members: [...group.members, member]);
    await _replaceGroup(updated);
  }

  Future<void> renameMemberInGroup(
    String groupId,
    String memberId,
    String newName,
  ) async {
    final group = getGroupById(groupId);
    if (group == null || newName.trim().isEmpty) return;
    final updatedMembers = group.members
        .map((m) => m.id == memberId ? m.copyWith(name: newName.trim()) : m)
        .toList();
    await _replaceGroup(group.copyWith(members: updatedMembers));
  }

  Future<void> removeMemberFromGroup(String groupId, String memberId) async {
    final group = getGroupById(groupId);
    if (group == null || group.members.length <= 1) return;
    final updatedMembers =
        group.members.where((m) => m.id != memberId).toList();
    await _replaceGroup(group.copyWith(members: updatedMembers));
  }

  /// Lets a user who joined a group via invite code claim an existing
  /// placeholder member as themselves, remapping all expenses & balances.
  Future<void> claimMemberAsMe(String groupId, String targetMemberId) async {
    final group = getGroupById(groupId);
    final me = _profile;
    if (group == null || me == null || targetMemberId == me.id) return;

    final newId = me.id;
    String remap(String id) => id == targetMemberId ? newId : id;

    final updated = group.copyWith(
      members: group.members
          .map((m) => m.id == targetMemberId
              ? GroupMember(
                  id: newId,
                  name: me.name,
                  username: me.username,
                  email: me.email,
                  avatarColorValue: me.avatarColorValue,
                )
              : m)
          .toList(),
      expenses: group.expenses.map((e) {
        return Expense(
          id: e.id,
          title: e.title,
          category: e.category,
          kind: e.kind,
          payers: e.payers
              .map((p) => p.copyWith(memberId: remap(p.memberId)))
              .toList(),
          expectedTotalAmount: e.expectedTotalAmount,
          recipientMemberId: e.recipientMemberId != null
              ? remap(e.recipientMemberId!)
              : null,
          splitType: e.splitType,
          involvedMemberIds: e.involvedMemberIds.map(remap).toList(),
          customWeights:
              e.customWeights.map((k, v) => MapEntry(remap(k), v)),
          budgetItemId: e.budgetItemId,
          note: e.note,
          createdByMemberId: remap(e.createdByMemberId),
          createdAt: e.createdAt,
          updatedAt: e.updatedAt,
        );
      }).toList(),
      budgetItems: group.budgetItems.map((b) {
        return EstimatedBudgetItem(
          id: b.id,
          title: b.title,
          category: b.category,
          estimatedAmount: b.estimatedAmount,
          splitType: b.splitType,
          involvedMemberIds: b.involvedMemberIds.map(remap).toList(),
          customWeights:
              b.customWeights.map((k, v) => MapEntry(remap(k), v)),
          note: b.note,
          createdAt: b.createdAt,
        );
      }).toList(),
    );

    await _replaceGroup(updated);
  }

  Future<void> addExpense(String groupId, Expense expense) async {
    final group = getGroupById(groupId);
    if (group == null) return;
    final updated = group.copyWith(expenses: [expense, ...group.expenses]);
    await _replaceGroup(updated);
  }

  Future<void> updateExpense(String groupId, Expense expense) async {
    final group = getGroupById(groupId);
    if (group == null) return;
    final updatedExpenses = group.expenses
        .map((e) => e.id == expense.id ? expense : e)
        .toList();
    await _replaceGroup(group.copyWith(expenses: updatedExpenses));
  }

  Future<void> deleteExpense(String groupId, String expenseId) async {
    final group = getGroupById(groupId);
    if (group == null) return;
    final updatedExpenses =
        group.expenses.where((e) => e.id != expenseId).toList();
    await _replaceGroup(group.copyWith(expenses: updatedExpenses));
  }

  Future<void> addPaymentToExistingExpense({
    required String groupId,
    required String expenseId,
    required String payerMemberId,
    required double amount,
  }) async {
    final group = getGroupById(groupId);
    if (group == null) return;
    final updatedExpenses = group.expenses.map((e) {
      if (e.id != expenseId) return e;
      final existingPayers = List<PayerEntry>.from(e.payers);
      final idx = existingPayers.indexWhere((p) => p.memberId == payerMemberId);
      if (idx >= 0) {
        existingPayers[idx] = existingPayers[idx]
            .copyWith(amount: existingPayers[idx].amount + amount);
      } else {
        existingPayers.add(PayerEntry(memberId: payerMemberId, amount: amount));
      }
      return e.copyWith(payers: existingPayers, updatedAt: DateTime.now());
    }).toList();
    await _replaceGroup(group.copyWith(expenses: updatedExpenses));
  }

  Future<void> addBudgetItem(
    String groupId,
    EstimatedBudgetItem item,
  ) async {
    final group = getGroupById(groupId);
    if (group == null) return;
    final updated =
        group.copyWith(budgetItems: [...group.budgetItems, item]);
    await _replaceGroup(updated);
  }

  Future<void> deleteBudgetItem(String groupId, String itemId) async {
    final group = getGroupById(groupId);
    if (group == null) return;
    final updated = group.copyWith(
      budgetItems: group.budgetItems.where((b) => b.id != itemId).toList(),
    );
    await _replaceGroup(updated);
  }

  Future<void> _replaceGroup(SplitGroup updated) async {
    _groups = _groups.map((g) => g.id == updated.id ? updated : g).toList();
    await _storage.saveGroups(_groups);
    notifyListeners();
    _autoPushGroup(updated);
  }

  Future<void> _autoPushGroup(SplitGroup group) async {
    if (!_syncConfig.isConfigured || !_syncConfig.autoSyncEnabled) return;
    _isSyncing = true;
    notifyListeners();
    final res = await SyncService.pushGroupToCloud(group, _syncConfig);
    _isSyncing = false;
    _syncStatusMessage = res.message;
    notifyListeners();
  }

  Future<SyncResult> syncGroupNow(String groupId) async {
    final group = getGroupById(groupId);
    if (group == null) {
      return const SyncResult(success: false, message: 'Group not found');
    }
    _isSyncing = true;
    notifyListeners();
    final pullRes =
        await SyncService.pullGroupFromCloud(group.inviteCode, _syncConfig);
    if (pullRes.success &&
        pullRes.group != null &&
        pullRes.group!.version > group.version) {
      await _replaceGroup(pullRes.group!);
      _isSyncing = false;
      _syncStatusMessage = 'Pulled newer group updates';
      notifyListeners();
      return pullRes;
    }
    final pushRes = await SyncService.pushGroupToCloud(group, _syncConfig);
    _isSyncing = false;
    _syncStatusMessage = pushRes.message;
    notifyListeners();
    return pushRes;
  }

  Future<SyncResult> joinGroupByCode(String codeOrInvite) async {
    final trimmed = codeOrInvite.trim();
    // 1. Try offline sync snapshot code (SPL1:...)
    final decoded = SyncService.importGroupCode(trimmed);
    if (decoded != null) {
      await _upsertImportedGroup(decoded);
      return SyncResult(
        success: true,
        message: 'Imported "${decoded.name}"',
        group: decoded,
      );
    }

    // 2. Otherwise try pulling by 6-char invite code from cloud
    if (_syncConfig.isConfigured) {
      _isSyncing = true;
      notifyListeners();
      final res = await SyncService.pullGroupFromCloud(trimmed, _syncConfig);
      _isSyncing = false;
      if (res.success && res.group != null) {
        await _upsertImportedGroup(res.group!);
      }
      notifyListeners();
      return res;
    }

    return const SyncResult(
      success: false,
      message: 'Paste a valid SPL1: sync code or enable Cloud Sync',
    );
  }

  Future<void> _upsertImportedGroup(SplitGroup imported) async {
    var groupToSave = imported;
    final me = _profile;
    if (me != null && !imported.members.any((m) => m.id == me.id)) {
      // Match existing member by username, email, or name so balances link to "You"
      final match = imported.members.where((m) {
        if (me.username.isNotEmpty &&
            m.username.toLowerCase() == me.username.toLowerCase()) {
          return true;
        }
        if (me.email.isNotEmpty &&
            m.email.toLowerCase() == me.email.toLowerCase()) {
          return true;
        }
        return m.name.toLowerCase() == me.name.toLowerCase();
      }).firstOrNull;

      if (match != null) {
        final oldId = match.id;
        final newId = me.id;
        String remap(String id) => id == oldId ? newId : id;

        groupToSave = imported.copyWith(
          members: imported.members
              .map((m) => m.id == oldId
                  ? m.copyWith(
                      name: me.name,
                      username: me.username,
                      email: me.email,
                    )
                  : m)
              .toList(),
          expenses: imported.expenses.map((e) {
            return Expense(
              id: e.id,
              title: e.title,
              category: e.category,
              kind: e.kind,
              payers: e.payers
                  .map((p) => p.copyWith(memberId: remap(p.memberId)))
                  .toList(),
              expectedTotalAmount: e.expectedTotalAmount,
              recipientMemberId: e.recipientMemberId != null
                  ? remap(e.recipientMemberId!)
                  : null,
              splitType: e.splitType,
              involvedMemberIds: e.involvedMemberIds.map(remap).toList(),
              customWeights: e.customWeights
                  .map((k, v) => MapEntry(remap(k), v)),
              budgetItemId: e.budgetItemId,
              note: e.note,
              createdByMemberId: remap(e.createdByMemberId),
              createdAt: e.createdAt,
              updatedAt: e.updatedAt,
            );
          }).toList(),
          budgetItems: imported.budgetItems.map((b) {
            return EstimatedBudgetItem(
              id: b.id,
              title: b.title,
              category: b.category,
              estimatedAmount: b.estimatedAmount,
              splitType: b.splitType,
              involvedMemberIds: b.involvedMemberIds.map(remap).toList(),
              customWeights: b.customWeights
                  .map((k, v) => MapEntry(remap(k), v)),
              note: b.note,
              createdAt: b.createdAt,
            );
          }).toList(),
        );
        // Note: copyWith creates new GroupMember with oldId unless we construct it:
        final fixedMembers = groupToSave.members
            .map((m) => m.id == oldId
                ? GroupMember(
                    id: newId,
                    name: me.name,
                    username: me.username,
                    email: me.email,
                    avatarColorValue: me.avatarColorValue,
                  )
                : m)
            .toList();
        groupToSave = groupToSave.copyWith(members: fixedMembers);
      }
    }

    final idx = _groups.indexWhere(
      (g) => g.id == groupToSave.id || g.inviteCode == groupToSave.inviteCode,
    );
    if (idx >= 0) {
      final copy = List<SplitGroup>.from(_groups);
      copy[idx] = groupToSave;
      _groups = copy;
    } else {
      _groups = [groupToSave, ..._groups];
    }
    await _storage.saveGroups(_groups);
    notifyListeners();
  }

  Future<void> updateSyncConfig(SyncConfig config) async {
    _syncConfig = config;
    await _storage.saveSyncConfig(config);
    notifyListeners();
  }

  String exportFullBackup() {
    final payload = {
      'profile': _profile?.toJson(),
      'friends': _friends.map((f) => f.toJson()).toList(),
      'groups': _groups.map((g) => g.toJson()).toList(),
    };
    return 'SPLB1:${base64Url.encode(utf8.encode(jsonEncode(payload)))}';
  }

  Future<bool> importFullBackup(String code) async {
    try {
      final trimmed = code.trim();
      if (!trimmed.startsWith('SPLB1:')) return false;
      final b64 =
          trimmed.substring(6).replaceAll(RegExp(r'\s+'), '');
      final raw = utf8.decode(base64Url.decode(base64Url.normalize(b64)));
      final map = jsonDecode(raw) as Map<String, dynamic>;

      if (map['profile'] != null) {
        _profile = UserProfile.fromJson(map['profile'] as Map<String, dynamic>);
        await _storage.saveProfile(_profile!);
      }
      if (map['friends'] != null) {
        _friends = (map['friends'] as List<dynamic>)
            .map((e) => Friend.fromJson(e as Map<String, dynamic>))
            .toList();
        await _storage.saveFriends(_friends);
      }
      if (map['groups'] != null) {
        _groups = (map['groups'] as List<dynamic>)
            .map((e) => SplitGroup.fromJson(e as Map<String, dynamic>))
            .toList();
        await _storage.saveGroups(_groups);
      }
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Builds an in-memory 5-friend trip sandbox matching the Room Advance
  /// scenario so users can play around without adding it to their real groups.
  SplitGroup createDemoSandboxGroup() {
    final me = _profile;
    final hamzaId = me?.id ?? 'm_hamza';
    final members = [
      GroupMember(
        id: hamzaId,
        name: me?.name ?? 'Hamza',
        username: me?.username ?? 'hamza',
        email: me?.email ?? '',
        avatarColorValue: avatarColors[0],
      ),
      const GroupMember(
        id: 'm_prashant',
        name: 'Prashant',
        username: 'prashant',
        avatarColorValue: 0xFF06B6D4,
      ),
      const GroupMember(
        id: 'm_krishna',
        name: 'Krishna',
        username: 'krishna',
        avatarColorValue: 0xFF10B981,
      ),
      const GroupMember(
        id: 'm_arivoli',
        name: 'Arivoli',
        username: 'arivoli',
        avatarColorValue: 0xFFEC4899,
      ),
      const GroupMember(
        id: 'm_ameen',
        name: 'Ameen',
        username: 'ameen',
        avatarColorValue: 0xFFF59E0B,
      ),
    ];

    final allIds = members.map((m) => m.id).toList();
    final now = DateTime.now();

    final demo = SplitGroup(
      id: _generateId('grp'),
      name: 'Goa Trip Villa',
      description: '5-friend trip with room advance & peer transfers',
      emoji: '🏖️',
      inviteCode: _generateInviteCode(),
      currencySymbol: '₹',
      members: members,
      budgetItems: [
        EstimatedBudgetItem(
          id: _generateId('bdg'),
          title: 'Full Villa Stay (Remaining + Advance)',
          category: 'Stay',
          estimatedAmount: 15000,
          splitType: SplitType.equal,
          involvedMemberIds: allIds,
          createdAt: now,
        ),
        EstimatedBudgetItem(
          id: _generateId('bdg'),
          title: 'Scooters & Fuel',
          category: 'Travel',
          estimatedAmount: 4000,
          splitType: SplitType.equal,
          involvedMemberIds: allIds,
          createdAt: now,
        ),
        EstimatedBudgetItem(
          id: _generateId('bdg'),
          title: 'Food & Drinks',
          category: 'Food',
          estimatedAmount: 6000,
          splitType: SplitType.equal,
          involvedMemberIds: allIds,
          createdAt: now,
        ),
      ],
      expenses: [
        Expense(
          id: _generateId('exp'),
          title: 'Room Advance (to Room Guy)',
          category: 'Stay',
          kind: TransactionKind.expense,
          payers: [
            const PayerEntry(memberId: 'm_arivoli', amount: 5000),
            PayerEntry(memberId: hamzaId, amount: 3750),
          ],
          expectedTotalAmount: 15000,
          splitType: SplitType.equal,
          involvedMemberIds: allIds,
          note: '₹8,750 paid so far; ₹6,250 balance due at check-in',
          createdByMemberId: hamzaId,
          createdAt: now.subtract(const Duration(hours: 3)),
          updatedAt: now.subtract(const Duration(hours: 3)),
        ),
        Expense(
          id: _generateId('exp'),
          title: 'Advance to Prashant',
          category: 'Transfer',
          kind: TransactionKind.transfer,
          payers: [PayerEntry(memberId: hamzaId, amount: 1000)],
          recipientMemberId: 'm_prashant',
          involvedMemberIds: [hamzaId, 'm_prashant'],
          createdByMemberId: hamzaId,
          createdAt: now.subtract(const Duration(hours: 2)),
          updatedAt: now.subtract(const Duration(hours: 2)),
        ),
        Expense(
          id: _generateId('exp'),
          title: 'Advance to Prashant',
          category: 'Transfer',
          kind: TransactionKind.transfer,
          payers: [const PayerEntry(memberId: 'm_krishna', amount: 1000)],
          recipientMemberId: 'm_prashant',
          involvedMemberIds: const ['m_krishna', 'm_prashant'],
          createdByMemberId: 'm_krishna',
          createdAt: now.subtract(const Duration(hours: 1)),
          updatedAt: now.subtract(const Duration(hours: 1)),
        ),
        Expense(
          id: _generateId('exp'),
          title: 'Advance to Hamza',
          category: 'Transfer',
          kind: TransactionKind.transfer,
          payers: [const PayerEntry(memberId: 'm_ameen', amount: 2000)],
          recipientMemberId: hamzaId,
          involvedMemberIds: ['m_ameen', hamzaId],
          createdByMemberId: 'm_ameen',
          createdAt: now.subtract(const Duration(minutes: 30)),
          updatedAt: now.subtract(const Duration(minutes: 30)),
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );

    return demo;
  }
}
