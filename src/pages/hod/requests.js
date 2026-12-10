/* ========================================
   HOD - Leave Requests of the department
   ======================================== */

import { getCurrentUser } from '../../auth.js';
import {
  getLeavesByDepartment, getDepartmentSettings, hodApproveLeave, hodRejectLeave, departmentLabel,
} from '../../store.js';
import {
  hodNav, statusChip, formatDateRange, showToast, showModal, renderPageHeader, escapeHtml, renderAvatar,
} from '../../helpers.js';

export default async function hodRequests(app) {
  const user = getCurrentUser();
  if (!user) return;
  if (!user.department) {
    app.innerHTML = `${renderPageHeader('Leave Requests', 'No department set')}
      <div class="page"><div class="empty-state">
        <span class="material-icons-outlined">info</span>
        <div class="empty-state-title">Department missing</div>
        <div class="empty-state-desc">Ask the admin to set your department.</div>
      </div></div>${hodNav('requests')}`;
    return;
  }

  const dept = user.department;
  let filter = 'Waiting';
  let special = false;

  async function render() {
    const [leavesAll, settings] = await Promise.all([getLeavesByDepartment(dept), getDepartmentSettings()]);
    special = !!settings[dept];

    let leaves = leavesAll;
    if (filter === 'Waiting') leaves = leavesAll.filter(l => l.approvalStatus === 'Pending' && l.hodStatus !== 'Approved');
    else if (filter === 'Cleared') leaves = leavesAll.filter(l => l.hodStatus === 'Approved' && l.approvalStatus !== 'Rejected');
    else if (filter === 'Rejected') leaves = leavesAll.filter(l => l.hodStatus === 'Rejected' || l.approvalStatus === 'Rejected');
    else if (filter === 'Pending') leaves = leavesAll.filter(l => l.approvalStatus === 'Pending');

    app.innerHTML = `
      ${renderPageHeader('Leave Requests', departmentLabel(dept))}
      <div class="page">
        <div class="card animate-fade-in" style="margin-bottom:var(--space-md);display:flex;gap:8px;align-items:flex-start;">
          <span class="material-icons-outlined" style="font-size:18px;color:${special ? 'var(--status-warning)' : 'var(--on-surface-variant)'};">info</span>
          <div style="font-size:12px;color:var(--on-surface-variant);">
            ${special
              ? 'Special period is ON. A leave goes to the caretaker only after you approve it.'
              : 'Special period is OFF. The caretaker approves these leaves directly. You can still reject a request.'}
          </div>
        </div>

        <div class="filter-tabs" id="hodFilters">
          ${[['Waiting', 'Waiting'], ['All', 'All'], ['Cleared', 'Cleared'], ['Pending', 'Pending'], ['Rejected', 'Rejected']].map(([v, t]) => `
            <button class="filter-tab ${filter === v ? 'active' : ''}" data-filter="${v}">${t}</button>
          `).join('')}
        </div>

        <div class="pending-list" style="margin-top:var(--space-md);">
          ${leaves.length ? leaves.map(l => {
            const student = l.student;
            if (!student) return '';
            const canAct = l.approvalStatus === 'Pending';
            return `
              <div class="leave-card animate-fade-in-up">
                <div class="leave-card-header">
                  <div class="leave-card-student">
                    ${renderAvatar(student, 'leave-card-avatar')}
                    <div>
                      <div class="leave-card-name">${escapeHtml(student.name)}</div>
                      <div class="leave-card-meta">${escapeHtml(student.registrationNo || student.email || '')} • ${escapeHtml(student.year || '')} Year</div>
                    </div>
                  </div>
                  ${statusChip(l.approvalStatus)}
                </div>
                <div class="leave-card-meta" style="margin:4px 0;">
                  ${formatDateRange(l.outDate, l.inDate)} • ${escapeHtml(l.type || '')}
                </div>
                ${l.reason ? `<div class="leave-card-reason">"${escapeHtml(l.reason)}"</div>` : ''}
                <div class="leave-card-meta" style="margin-top:6px;">
                  <span class="chip ${l.hodStatus === 'Approved' ? 'chip-approved' : l.hodStatus === 'Rejected' ? 'chip-rejected' : 'chip-pending'}" style="font-size:10px;">
                    HOD ${escapeHtml(l.hodStatus)}
                  </span>
                  ${l.hodRemark ? `<span style="margin-left:6px;">${escapeHtml(l.hodRemark)}</span>` : ''}
                  ${student.guardianPhone ? ` <span style="margin-left:6px;">Guardian: ${escapeHtml(student.guardianPhone)}</span>` : ''}
                </div>
                ${canAct ? `
                  <div class="leave-card-actions" style="margin-top:var(--space-sm);">
                    ${l.hodStatus !== 'Approved' ? `
                      <button class="btn btn-success btn-sm" style="flex:1;" data-approve="${escapeHtml(l.leaveId)}">Approve</button>
                    ` : ''}
                    <button class="btn btn-danger btn-sm" style="flex:1;" data-reject="${escapeHtml(l.leaveId)}">Reject</button>
                  </div>
                ` : ''}
              </div>
            `;
          }).join('') : `
            <div class="empty-state">
              <span class="material-icons-outlined">inbox</span>
              <div class="empty-state-title">Nothing here</div>
              <div class="empty-state-desc">No ${filter.toLowerCase()} leave requests for ${escapeHtml(dept)}.</div>
            </div>
          `}
        </div>
      </div>
      ${hodNav('requests')}
    `;

    document.querySelectorAll('#hodFilters .filter-tab').forEach(tab => {
      tab.addEventListener('click', async () => { filter = tab.dataset.filter; await render(); });
    });

    document.querySelectorAll('[data-approve]').forEach(btn => {
      btn.addEventListener('click', () => {
        const id = btn.dataset.approve;
        showModal('Approve leave', 'Clear this leave for the caretaker? The caretaker still issues the outpass.', async () => {
          try {
            await hodApproveLeave(id, user.id);
            showToast('Cleared for the caretaker', 'success');
            await render();
          } catch (err) {
            showToast(err.message || 'Could not approve', 'error');
          }
        }, 'Approve', 'btn-success');
      });
    });

    document.querySelectorAll('[data-reject]').forEach(btn => {
      btn.addEventListener('click', () => {
        const id = btn.dataset.reject;
        const modal = document.createElement('div');
        modal.className = 'modal-backdrop';
        modal.innerHTML = `
          <div class="modal">
            <div class="modal-title">Reject leave</div>
            <div class="modal-body">
              <p style="margin-bottom:8px;font-size:13px;">Write a short reason for the student.</p>
              <textarea class="form-textarea" id="hodRejectReason" rows="3" placeholder="Reason for rejection"></textarea>
            </div>
            <div class="modal-actions">
              <button class="btn btn-secondary btn-sm" id="hodCancel">Cancel</button>
              <button class="btn btn-danger btn-sm" id="hodConfirm">Reject</button>
            </div>
          </div>`;
        document.body.appendChild(modal);
        modal.querySelector('#hodCancel').onclick = () => modal.remove();
        modal.onclick = (e) => { if (e.target === modal) modal.remove(); };
        modal.querySelector('#hodConfirm').onclick = async () => {
          const reason = modal.querySelector('#hodRejectReason').value.trim();
          if (!reason) { showToast('Please write a reason', 'error'); return; }
          try {
            await hodRejectLeave(id, user.id, reason);
            showToast('Request rejected', 'error');
            modal.remove();
            await render();
          } catch (err) {
            showToast(err.message || 'Could not reject', 'error');
          }
        };
      });
    });
  }

  await render();
}
