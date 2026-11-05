'use strict';
'require view';
'require form';
'require tools.widgets as widgets';

return view.extend({
	render: function() {
		let m, s, o;

		m = new form.Map('simplewan', _('SimpleWAN Failover'),
			_('Two-WAN failover by reordering the IPv4 default routes. The daemon never blackholes traffic: if no WAN looks healthy it leaves routing untouched.'));

		s = m.section(form.TypedSection, 'globals', _('Globals'));
		s.anonymous = true;
		s.addremove = false;

		o = s.option(form.Flag, 'enabled', _('Enabled'));
		o.rmempty = false;

		o = s.option(widgets.NetworkSelect, 'primary', _('Primary interface'),
			_('Preferred while healthy. Set its metric lower than the backup in the Network config.'));
		o.nocreate = true;

		o = s.option(widgets.NetworkSelect, 'backup', _('Backup interface'),
			_('Used when the primary is unhealthy.'));
		o.nocreate = true;
		o.validate = function(section_id, value) {
			const primary = this.section.formvalue(section_id, 'primary');
			if (value && value == primary)
				return _('The backup interface must differ from the primary.');
			return true;
		};

		o = s.option(form.Value, 'ping_target', _('Ping target'),
			_('Single IPv4 address pinged out of each WAN.'));
		o.datatype = 'ip4addr("nomask")';

		o = s.option(form.Value, 'recovery_time', _('Recovery hold (s)'),
			_('How long the primary must stay healthy before switching back to it after a failover. Detection cadence and loss thresholds are fixed in the daemon.'));
		o.datatype = 'uinteger';

		o = s.option(form.Flag, 'flush_conntrack', _('Flush conntrack on switch'));

		s = m.section(form.NamedSection, 'notify', 'notify', _('Email notifications (Postmark)'));
		s.addremove = false;

		o = s.option(form.Flag, 'enabled', _('Enabled'));

		o = s.option(form.Value, 'postmark_token', _('Postmark server token'));
		o.password = true;

		o = s.option(form.Value, 'mail_from', _('From (verified sender)'));
		o = s.option(form.Value, 'mail_to', _('To'));
		o = s.option(form.Value, 'subject_prefix', _('Subject prefix'));

		return m.render();
	}
});
