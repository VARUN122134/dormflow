import { getCurrentUser } from '../../auth.js';
import { getSystemStats, getRecentGateActivity, getUsers, getMonthlyLeaveTrends } from '../../store.js';
import { adminNav, formatRelativeTime, renderPageHeader, getInitials, escapeHtml } from '../../helpers.js';
import { Chart } from 'chart.js';

export default async function adminDashboard(app) {
  const user = getCurrentUser();
  if (!user) return;

  const [stats, recentActivity, allUsers, trendData] = await Promise.all([
    getSystemStats(),
    getRecentGateActivity(5),
    getUsers(),
    getMonthlyLeaveTrends(6),
  ]);
  const caretakers = allUsers.filter(u => u.role === 'boys_caretaker' || u.role === 'girls_caretaker');
  const security = allUsers.filter(u => u.role === 'security');
  let chartInstance = null;

  app.innerHTML = `
    <header class="page-header">
      <div style="display:flex;align-items:center;gap:12px;">
        <img src="logo.png" alt="Anna University Logo" style="width: 36px; height: 36px; object-fit: contain;" />
        <div>
          <div class="page-header-title">UCE IT</div>
          <div class="page-header-subtitle">System Admin</div>
        </div>
      </div>
      <div style="display:flex;align-items:center;gap:var(--space-sm);">
        <span class="material-icons-outlined" style="color:var(--on-surface-variant);" title="Notifications">notifications</span>
        <div style="width:36px;height:36px;border-radius:50%;background:var(--primary-fixed);color:var(--primary-container);display:flex;align-items:center;justify-content:center;font-weight:700;font-size:14px;">${getInitials(user.name)}</div>
      </div>
    </header>

    <nav class="sidebar-nav">
      <a href="#/admin/dashboard" class="sidebar-item active">
        <span class="material-icons-outlined">analytics</span> System Reports
      </a>
      <a href="#/admin/users" class="sidebar-item">
        <span class="material-icons-outlined">badge</span> Staff Management
      </a>
      <a href="#/admin/configuration" class="sidebar-item">
        <span class="material-icons-outlined">settings_applications</span> Configurations
      </a>
      <a href="#/admin/audit" class="sidebar-item">
        <span class="material-icons-outlined">history_edu</span> Audit Logs
      </a>
      <a href="#/admin/settings" class="sidebar-item">
        <span class="material-icons-outlined">settings</span> Settings
      </a>
    </nav>

    <div class="page">
      <h2 style="margin-bottom:var(--space-xs);">System Health Overview</h2>

      <div class="admin-health-grid" style="margin-top:var(--space-md);">
        <div class="stat-card animate-fade-in">
          <div class="stat-value">${stats.totalUsers.toLocaleString()}</div>
          <div class="stat-label">Active Users</div>
          <div class="stat-trend neutral">
            <span class="material-icons-outlined" style="font-size:14px;">badge</span> ${stats.totalStaff} staff
          </div>
        </div>
        <div class="stat-card animate-fade-in">
          <div class="stat-value">${stats.totalStudents.toLocaleString()}</div>
          <div class="stat-label">Students</div>
          <div class="stat-trend neutral">
            <span class="material-icons-outlined" style="font-size:14px;">school</span> ${stats.totalLeaves} leaves
          </div>
        </div>
        <div class="stat-card animate-fade-in">
          <div class="stat-value">${stats.pendingLeaves.toLocaleString()}</div>
          <div class="stat-label">Pending Requests</div>
          <div class="stat-trend ${stats.pendingLeaves > 0 ? 'up' : 'neutral'}">
            <span class="material-icons-outlined" style="font-size:14px;">${stats.pendingLeaves > 0 ? 'pending_actions' : 'check_circle'}</span> ${stats.pendingLeaves > 0 ? 'Needs action' : 'All clear'}
          </div>
        </div>
      </div>

      <div class="section-title">Monthly Leave Trends</div>
      <div class="chart-container animate-fade-in">
        <canvas id="monthlyChart"></canvas>
      </div>

      <div class="section-title">Staff Capacity</div>
      <div class="card animate-fade-in" style="margin-bottom:var(--space-lg);">
        <p class="body-md text-muted">
          Managing <strong>${caretakers.length}</strong> active Caretakers and <strong>${security.length}</strong> Gate Security Officers across campus.
        </p>
        <div style="display:flex;gap:var(--space-sm);margin-top:var(--space-md);flex-wrap:wrap;">
          ${caretakers.map(w => `
            <div class="chip chip-info">${escapeHtml(w.name)} — ${escapeHtml(w.hostelType || 'Staff')}</div>
          `).join('')}
          ${security.map(s => `
            <div class="chip chip-neutral">${escapeHtml(s.name)} — Gate</div>
          `).join('')}
        </div>
      </div>

      <div class="section-title">Recent System Activity</div>
      <div class="card animate-fade-in">
        ${recentActivity.length > 0 ? recentActivity.map(a => `
          <div class="activity-item">
            <div class="activity-icon ${a.action === 'IN' ? 'icon-success' : 'icon-warning'}">
              <span class="material-icons-outlined">${a.action === 'IN' ? 'login' : 'logout'}</span>
            </div>
            <div class="activity-content">
              <div class="activity-title">${escapeHtml(a.studentName)}</div>
              <div class="activity-desc">${escapeHtml(a.hostelType)} Hostel • Gate ${a.action}</div>
            </div>
            <div class="activity-time">${formatRelativeTime(a.timestamp)}</div>
          </div>
        `).join('') : `
          <div class="body-md text-muted" style="padding:var(--space-md);text-align:center;">No recent system activity</div>
        `}
      </div>
    </div>
    ${adminNav('dashboard')}
  `;

  renderMonthlyChart(trendData);

  return () => {
    if (chartInstance) {
      chartInstance.destroy();
      chartInstance = null;
    }
  };

  function renderMonthlyChart(data) {
    const canvas = document.getElementById('monthlyChart');
    if (!canvas) return;

    chartInstance = new Chart(canvas, {
      type: 'line',
      data: {
        labels: data.labels,
        datasets: [
          {
            label: 'Boys Hostel',
            data: data.boys,
            borderColor: 'rgba(26, 86, 219, 0.8)',
            backgroundColor: 'rgba(26, 86, 219, 0.1)',
            fill: true,
            tension: 0.4,
            borderWidth: 2,
            pointRadius: 4,
            pointBackgroundColor: '#1a56db',
          },
          {
            label: 'Girls Hostel',
            data: data.girls,
            borderColor: 'rgba(173, 59, 0, 0.8)',
            backgroundColor: 'rgba(173, 59, 0, 0.1)',
            fill: true,
            tension: 0.4,
            borderWidth: 2,
            pointRadius: 4,
            pointBackgroundColor: '#ad3b00',
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: { position: 'bottom', labels: { font: { family: 'Inter', size: 12 }, usePointStyle: true } },
        },
        scales: {
          y: { beginAtZero: true, precision: 0, grid: { color: 'rgba(0,0,0,0.05)' }, ticks: { font: { family: 'Inter', size: 11 }, precision: 0 } },
          x: { grid: { display: false }, ticks: { font: { family: 'Inter', size: 11 } } },
        },
      },
    });
  }
}
