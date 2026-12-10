/* ========================================
   HOD - Profile
   ======================================== */

import { getCurrentUser, changePassword, logout } from '../../auth.js';
import { navigate } from '../../router.js';
import { getDepartmentStudents, departmentLabel } from '../../store.js';
import { hodNav, showToast, renderPageHeader, escapeHtml, getInitials, renderAvatar } from '../../helpers.js';

export default async function hodProfile(app) {
  const user = getCurrentUser();
  if (!user) return;

  let count = 0;
  try {
    if (user.department) count = (await getDepartmentStudents(user.department)).length;
  } catch (_) { /* keep zero */ }

  app.innerHTML = `
    ${renderPageHeader('UCE IT', '')}
    <div class="page">
      <div style="display:flex;justify-content:center;margin-bottom:var(--space-md);" class="animate-scale-in">
        ${renderAvatar(user, 'profile-avatar-large')}
      </div>
      <div class="profile-name">${escapeHtml(user.name)}</div>
      <div class="profile-location">Head of Department • ${escapeHtml(departmentLabel(user.department))}</div>

      <div class="profile-section card animate-fade-in" style="margin-top:var(--space-md);">
        <div class="profile-section-title">Details</div>
        <div class="profile-field">
          <span class="profile-field-label">Email</span>
          <span class="profile-field-value">${escapeHtml(user.email || '—')}</span>
        </div>
        <div class="profile-field">
          <span class="profile-field-label">Department</span>
          <span class="profile-field-value">${escapeHtml(departmentLabel(user.department))}</span>
        </div>
        <div class="profile-field">
          <span class="profile-field-label">Students</span>
          <span class="profile-field-value">${count}</span>
        </div>
        <div class="profile-field">
          <span class="profile-field-label">Phone</span>
          <span class="profile-field-value">${escapeHtml(user.phone || '—')}</span>
        </div>
      </div>

      <div class="profile-section card animate-fade-in">
        <div class="profile-section-title">Change Password</div>
        <div class="form-group">
          <label class="form-label" for="cpCurrent">Current Password</label>
          <input class="form-input" type="password" id="cpCurrent" placeholder="Enter current password" />
        </div>
        <div class="form-group">
          <label class="form-label" for="cpNew">New Password</label>
          <input class="form-input" type="password" id="cpNew" placeholder="At least 6 characters" minlength="6" />
        </div>
        <div class="form-group">
          <label class="form-label" for="cpConfirm">Confirm New Password</label>
          <input class="form-input" type="password" id="cpConfirm" placeholder="Confirm new password" />
        </div>
        <button class="btn btn-secondary btn-block btn-sm" id="changePwBtn" style="margin-top:8px;">
          <span class="material-icons-outlined" style="font-size:18px;">lock_reset</span> Update Password
        </button>
      </div>

      <button class="btn btn-ghost btn-block" id="hodLogout" style="margin-top:var(--space-md);color:var(--status-danger);">
        <span class="material-icons-outlined" style="font-size:18px;">logout</span> Sign out
      </button>
    </div>
    ${hodNav('profile')}
  `;

  document.getElementById('changePwBtn')?.addEventListener('click', async () => {
    const cur = document.getElementById('cpCurrent').value;
    const nw = document.getElementById('cpNew').value;
    const cf = document.getElementById('cpConfirm').value;
    if (!cur || !nw) { showToast('Fill all the fields', 'error'); return; }
    if (nw.length < 6) { showToast('New password must have 6 characters or more', 'error'); return; }
    if (nw !== cf) { showToast('The new passwords do not match', 'error'); return; }
    try {
      await changePassword(cur, nw);
      showToast('Password updated', 'success');
      document.getElementById('cpCurrent').value = '';
      document.getElementById('cpNew').value = '';
      document.getElementById('cpConfirm').value = '';
    } catch (err) {
      showToast(err.message || 'Could not update the password', 'error');
    }
  });

  document.getElementById('hodLogout')?.addEventListener('click', async () => {
    if (!confirm('Sign out of UCE IT?')) return;
    await logout();
    showToast('Signed out', 'info');
    navigate('#/login');
  });
}
