/* ========================================
   HOD - Students of the department
   ======================================== */

import { getCurrentUser } from '../../auth.js';
import { getDepartmentStudents, updateUser, departmentLabel } from '../../store.js';
import { hodNav, showToast, renderPageHeader, escapeHtml, renderAvatar } from '../../helpers.js';

export default async function hodStudents(app) {
  const user = getCurrentUser();
  if (!user) return;
  if (!user.department) {
    app.innerHTML = `${renderPageHeader('Students', 'No department set')}
      <div class="page"><div class="empty-state">
        <span class="material-icons-outlined">info</span>
        <div class="empty-state-title">Department missing</div>
        <div class="empty-state-desc">Ask the admin to set your department.</div>
      </div></div>${hodNav('students')}`;
    return;
  }

  const dept = user.department;
  let search = '';
  let yearFilter = 'All';

  async function render() {
    let students = await getDepartmentStudents(dept);
    if (yearFilter !== 'All') students = students.filter(s => String(s.year) === yearFilter);
    if (search) {
      const q = search.toLowerCase();
      students = students.filter(s =>
        (s.name || '').toLowerCase().includes(q) ||
        (s.registrationNo || '').toLowerCase().includes(q) ||
        (s.roomNumber || '').toLowerCase().includes(q)
      );
    }

    app.innerHTML = `
      ${renderPageHeader('Students', `${departmentLabel(dept)} • ${students.length}`)}
      <div class="page">
        <div style="position:relative;margin-bottom:var(--space-sm);">
          <span class="material-icons-outlined" style="position:absolute;left:12px;top:50%;transform:translateY(-50%);font-size:20px;color:var(--outline);">search</span>
          <input class="form-input" type="text" id="hodSearch" placeholder="Search name, register number or room" style="padding-left:40px;" value="${escapeHtml(search)}" />
        </div>

        <div class="filter-tabs" id="yearFilters">
          ${['All', '1', '2', '3', '4'].map(y => `
            <button class="filter-tab ${yearFilter === y ? 'active' : ''}" data-year="${y}">${y === 'All' ? 'All years' : 'Year ' + y}</button>
          `).join('')}
        </div>

        <div style="display:flex;flex-direction:column;gap:var(--space-sm);margin-top:var(--space-md);">
          ${students.length ? students.map(s => `
            <div class="user-card animate-fade-in-up">
              ${renderAvatar(s, 'user-card-avatar')}
              <div class="user-card-info">
                <div class="user-card-name">${escapeHtml(s.name)}</div>
                <div class="user-card-id">${escapeHtml(s.registrationNo || s.email || '')}</div>
                <div style="margin-top:4px;display:flex;gap:4px;flex-wrap:wrap;">
                  ${s.year ? `<span class="chip chip-info" style="font-size:10px;padding:2px 8px;">Year ${escapeHtml(String(s.year))}</span>` : ''}
                  ${s.hostelType ? `<span class="chip chip-neutral" style="font-size:10px;padding:2px 8px;">${escapeHtml(s.hostelType)}</span>` : ''}
                  ${s.roomNumber ? `<span class="chip chip-neutral" style="font-size:10px;padding:2px 8px;">Room ${escapeHtml(s.roomNumber)}</span>` : ''}
                  ${!s.isApproved ? `<span class="chip chip-pending" style="font-size:10px;padding:2px 8px;">Pending</span>` : ''}
                </div>
              </div>
              <button class="btn btn-icon btn-ghost" style="width:36px;height:36px;" data-edit="${escapeHtml(s.id)}" title="Edit student">
                <span class="material-icons-outlined" style="font-size:18px;color:var(--primary);">edit</span>
              </button>
            </div>
          `).join('') : `
            <div class="empty-state">
              <span class="material-icons-outlined">groups</span>
              <div class="empty-state-title">No students found</div>
              <div class="empty-state-desc">No student of ${escapeHtml(dept)} matches this search.</div>
            </div>
          `}
        </div>
      </div>
      ${hodNav('students')}
    `;

    const input = document.getElementById('hodSearch');
    input?.addEventListener('input', async (e) => {
      search = e.target.value;
      await render();
      const again = document.getElementById('hodSearch');
      if (again) { again.focus(); again.setSelectionRange(again.value.length, again.value.length); }
    });

    document.querySelectorAll('#yearFilters .filter-tab').forEach(tab => {
      tab.addEventListener('click', async () => { yearFilter = tab.dataset.year; await render(); });
    });

    document.querySelectorAll('[data-edit]').forEach(btn => {
      btn.addEventListener('click', () => {
        const student = students.find(s => s.id === btn.dataset.edit);
        if (!student) return;
        const modal = document.createElement('div');
        modal.className = 'modal-backdrop';
        modal.innerHTML = `
          <div class="modal">
            <div class="modal-title">Edit student</div>
            <div class="modal-body">
              <div class="form-group">
                <label class="form-label">Name</label>
                <input class="form-input" id="edName" value="${escapeHtml(student.name || '')}" />
              </div>
              <div class="form-group">
                <label class="form-label">Year</label>
                <select class="form-select" id="edYear">
                  ${['1', '2', '3', '4'].map(y => `<option value="${y}" ${String(student.year) === y ? 'selected' : ''}>Year ${y}</option>`).join('')}
                </select>
              </div>
              <div class="form-group">
                <label class="form-label">Room number</label>
                <input class="form-input" id="edRoom" value="${escapeHtml(student.roomNumber || '')}" />
              </div>
              <div class="form-group">
                <label class="form-label">Phone</label>
                <input class="form-input" id="edPhone" value="${escapeHtml(student.phone || '')}" />
              </div>
            </div>
            <div class="modal-actions">
              <button class="btn btn-secondary btn-sm" id="edCancel">Cancel</button>
              <button class="btn btn-primary btn-sm" id="edSave">Save</button>
            </div>
          </div>`;
        document.body.appendChild(modal);
        modal.querySelector('#edCancel').onclick = () => modal.remove();
        modal.onclick = (e) => { if (e.target === modal) modal.remove(); };
        modal.querySelector('#edSave').onclick = async () => {
          const name = modal.querySelector('#edName').value.trim();
          if (!name) { showToast('Name is required', 'error'); return; }
          try {
            await updateUser(student.id, {
              name,
              year: modal.querySelector('#edYear').value,
              roomNumber: modal.querySelector('#edRoom').value.trim(),
              phone: modal.querySelector('#edPhone').value.trim(),
            });
            showToast('Student updated', 'success');
            modal.remove();
            await render();
          } catch (err) {
            showToast(err.message || 'Could not save', 'error');
          }
        };
      });
    });
  }

  await render();
}
