/* ========================================
   HOD - Department Dashboard
   ======================================== */

import { getCurrentUser } from '../../auth.js';
import {
  getDepartmentStudents, getLeavesByDepartment, getDepartmentSettings, setSpecialPeriod, departmentLabel,
} from '../../store.js';
import { hodNav, showToast, showModal, renderPageHeader, escapeHtml, formatDateRange, statusChip } from '../../helpers.js';

export default async function hodDashboard(app) {
  const user = getCurrentUser();
  if (!user) return;

  if (!user.department) {
    app.innerHTML = `${renderPageHeader('Department Head', 'No department set')}
      <div class="page">
        <div class="empty-state">
          <span class="material-icons-outlined">info</span>
          <div class="empty-state-title">Department missing</div>
          <div class="empty-state-desc">Ask the admin to set your department (CSE, ECE, EEE, MECH or CIVIL).</div>
        </div>
      </div>
      ${hodNav('dashboard')}`;
    return;
  }

  const dept = user.department;

  async function render() {
    const [students, leaves, settings] = await Promise.all([
      getDepartmentStudents(dept),
      getLeavesByDepartment(dept),
      getDepartmentSettings(),
    ]);

    const special = !!settings[dept];
    const pendingHod = leaves.filter(l => l.approvalStatus === 'Pending' && l.hodStatus !== 'Approved');
    const waitingCaretaker = leaves.filter(l => l.approvalStatus === 'Pending' && l.hodStatus === 'Approved');
    const approved = leaves.filter(l => l.approvalStatus === 'Approved');

    app.innerHTML = `
      ${renderPageHeader('Department Head', departmentLabel(dept))}
      <div class="page">

        <div class="card animate-fade-in" style="margin-bottom:var(--space-md);">
          <div style="display:flex;align-items:center;justify-content:space-between;gap:var(--space-sm);">
            <div style="min-width:0;">
              <div style="font-weight:700;font-size:14px;">Special period</div>
              <div style="font-size:12px;color:var(--on-surface-variant);margin-top:2px;">
                ${special
                  ? 'On. A leave needs your approval before the caretaker can approve it.'
                  : 'Off. The caretaker approves leaves directly.'}
              </div>
            </div>
            <button id="toggleSpecial" class="btn ${special ? 'btn-danger' : 'btn-success'} btn-sm" style="flex:none;">
              ${special ? 'Stop' : 'Start'}
            </button>
          </div>
        </div>

        <div class="stats-grid" style="display:grid;grid-template-columns:1fr 1fr;gap:var(--space-sm);margin-bottom:var(--space-md);">
          <div class="card animate-fade-in">
            <div style="font-size:24px;font-weight:800;">${students.length}</div>
            <div style="font-size:12px;color:var(--on-surface-variant);">Students</div>
          </div>
          <div class="card animate-fade-in">
            <div style="font-size:24px;font-weight:800;color:${pendingHod.length ? 'var(--status-warning)' : 'inherit'};">${pendingHod.length}</div>
            <div style="font-size:12px;color:var(--on-surface-variant);">Waiting for you</div>
          </div>
          <div class="card animate-fade-in">
            <div style="font-size:24px;font-weight:800;">${waitingCaretaker.length}</div>
            <div style="font-size:12px;color:var(--on-surface-variant);">With caretaker</div>
          </div>
          <div class="card animate-fade-in">
            <div style="font-size:24px;font-weight:800;">${approved.length}</div>
            <div style="font-size:12px;color:var(--on-surface-variant);">Approved leaves</div>
          </div>
        </div>

        <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:var(--space-sm);">
          <div style="font-weight:700;font-size:14px;">Leave requests</div>
          <a href="#/hod/requests" style="font-size:12px;color:var(--primary);text-decoration:none;font-weight:600;">See all</a>
        </div>

        <div class="pending-list">
          ${leaves.length ? leaves.slice(0, 5).map(l => `
            <div class="leave-card animate-fade-in-up">
              <div class="leave-card-header">
                <div class="leave-card-student">
                  <div class="leave-card-avatar">${escapeHtml((l.student?.name || 'U').slice(0, 1))}</div>
                  <div>
                    <div class="leave-card-name">${escapeHtml(l.student?.name || 'Student')}</div>
                    <div class="leave-card-meta">${escapeHtml(l.student?.registrationNo || '')} • ${formatDateRange(l.outDate, l.inDate)}</div>
                  </div>
                </div>
                ${statusChip(l.approvalStatus)}
              </div>
              <div class="leave-card-meta" style="margin-top:4px;">
                HOD: ${l.hodStatus}${l.hodRemark ? ` — ${escapeHtml(l.hodRemark)}` : ''}
              </div>
            </div>
          `).join('') : `
            <div class="empty-state">
              <span class="material-icons-outlined">inbox</span>
              <div class="empty-state-title">No requests</div>
              <div class="empty-state-desc">Your department has no leave requests yet.</div>
            </div>
          `}
        </div>
      </div>
      ${hodNav('dashboard')}
    `;

    document.getElementById('toggleSpecial')?.addEventListener('click', () => {
      if (special) {
        showModal(
          'Stop special period',
          `Stop the special period for ${dept}? The caretaker will approve leaves directly again.`,
          async () => {
            try {
              await setSpecialPeriod(dept, false);
              showToast('Special period stopped', 'success');
              await render();
            } catch (err) {
              showToast(err.message || 'Could not change the setting', 'error');
            }
          },
          'Stop',
          'btn-danger'
        );
      } else {
        showModal(
          'Start special period',
          `Start the special period for ${dept}? From now on a leave needs your approval before the caretaker can approve it.`,
          async () => {
            try {
              await setSpecialPeriod(dept, true);
              showToast('Special period started', 'success');
              await render();
            } catch (err) {
              showToast(err.message || 'Could not change the setting', 'error');
            }
          },
          'Start',
          'btn-success'
        );
      }
    });
  }

  await render();
}
