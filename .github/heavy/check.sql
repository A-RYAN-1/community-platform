\pset footer off
select 'project', p.title, u.username, p.difficulty_level, coalesce(p.moderation,'-'), p.is_draft, p.deleted, p.published_at is null, p.comment_count, (select count(*) from project_steps s where s.project_id=p.id), (select count(*) from remakes r where r.project_id=p.id), (current_date - p.created_at::date) from projects p join profiles u on u.id=p.created_by order by p.title;
select 'research', r.title, u.username, r.status, r.collaborators, r.is_draft, r.deleted, (select string_agg(x.title||'#'||x."order"||case when x.is_draft then ' draft' else '' end, '; ' order by x."order") from research_updates x where x.research_id=r.id) from research r join profiles u on u.id=r.created_by order by r.title;
select 'question', q.title, u.username, q.is_draft, q.deleted, q.comment_count, a.username from questions q join profiles u on u.id=q.created_by left join comments c on c.id=q.accepted_answer_id left join profiles a on a.id=c.created_by order by q.title;
select 'news', n.title, u.username, n.is_draft, n.deleted, n.content_reach, n.poll is not null, (select string_agg(b.name,',') from news_badges_relations nb join profile_badges b on b.id=nb.profile_badge_id where nb.news_id=n.id), n.summary from news n join profiles u on u.id=n.created_by order by n.title;
select 'option', description, vote_count, (select count(*) from poll_votes v where v.poll_option_id=o.id) from poll_options o order by description;
select 'pin', u.username, m.moderation, coalesce(m.moderation_feedback,'-'), m.name from map_pins m join profiles u on u.id=m.profile_id order by u.username;
select 'organisation', username, moderation, coalesce(moderation_feedback,'-') from profiles where moderation is not null order by username;
select 'votes', content_type, count(*) from useful_votes group by 2 order by 2;
select 'BAD comment count', q.title from questions q where q.comment_count <> (select count(*) from comments c where c.source_type='questions' and c.source_id=q.id and c.deleted is not true);
select 'BAD vote count', o.description from poll_options o where o.vote_count <> (select count(*) from poll_votes v where v.poll_option_id=o.id);
select 'BAD project tag', p.title from projects p, unnest(p.tags) t where not exists (select 1 from tags g where g.id::text=t);
select 'BAD research tag', r.title from research r, unnest(r.tags) t where not exists (select 1 from tags g where g.id::text=t);
select 'BAD pin', u.username from map_pins m join profiles u on u.id=m.profile_id where u.moderation is not null and (m.moderation, coalesce(m.moderation_feedback,'')) is distinct from (u.moderation, coalesce(u.moderation_feedback,''));
select 'BAD future date', title from projects where created_at > now() + interval '1 minute';
select 'comments', source_type, count(*), count(*) filter (where parent_id is not null), count(*) filter (where deleted) from comments group by 2 order by 2;
select 'messages', count(*) from messages;
select 'shares', event, count(*) from share_events group by 2 order by 2;
select 'codes', code, active from ambassador_codes order by code;
select 'downloads', count(*), (select sum(file_download_count) from projects) from file_downloads;
select 'notifications', action_type, count(*), count(*) filter (where not is_read) from notifications group by 2 order by 2;
select 'BAD comment count ' || t.kind, t.id from (
  select 'projects' kind, id, comment_count from projects union all select 'news', id, comment_count from news union all select 'research_updates', id, comment_count from research_updates
) t where coalesce(t.comment_count,0) <> (select count(*) from comments c where c.source_type=t.kind and c.source_id=t.id and c.deleted is not true);
select 'BAD actor outside membership', a.what, p.username, a.at from (
  select 'comment' what, created_by id, created_at at from comments union all
  select 'message', sender_id, created_at from messages union all
  select 'share', profile_id, created_at from share_events where event='shared' union all
  select 'download', profile_id, downloaded_at from file_downloads
) a join profiles p on p.id=a.id where a.at < p.created_at or a.at > p.last_visited + interval '1 minute';
select 'BAD reply before parent', c.id from comments c join comments p on p.id=c.parent_id where c.created_at <= p.created_at;
select 'BAD comment before its post', c.id from comments c join projects p on c.source_type='projects' and p.id=c.source_id where c.created_at < p.created_at;
