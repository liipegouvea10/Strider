-- Limit new social videos to 15 seconds. Existing posts are preserved.
create or replace function public.strider_publish_social(p_expected_user uuid,p_id uuid,p_caption text,p_media jsonb default '[]') returns void language plpgsql security definer set search_path='' as $$
declare old public.strider_posts;m jsonb;sanitized jsonb:='[]';
begin
 if auth.uid() is distinct from p_expected_user or not public.strider_account_active() then raise exception 'Authentication required';end if;
 if p_caption is null or length(p_caption)>3000 or jsonb_typeof(p_media) is distinct from 'array' or jsonb_array_length(p_media)>1 or (length(btrim(p_caption))=0 and jsonb_array_length(p_media)=0) then raise exception 'Invalid post';end if;
 perform public.strider_ensure_profile();
 perform 1 from public.strider_profiles where user_id=auth.uid() for update;
 for m in select value from jsonb_array_elements(p_media) loop
  if coalesce(m->>'kind','') not in('photo','video') or not exists(select from storage.objects o where bucket_id='strider-social' and o.name=m->>'storage' and (storage.foldername(o.name))[1]=auth.uid()::text
   and ((m->>'kind'='photo' and metadata->>'mimetype' in('image/png','image/jpeg','image/webp')) or (m->>'kind'='video' and metadata->>'mimetype'='video/mp4'))) then raise exception 'Invalid social media';end if;
  if m->>'kind'='video' and (jsonb_typeof(m->'duration') is distinct from 'number' or (m->>'duration')::numeric not between 0.1 and 15) then raise exception 'Video exceeds 15 seconds';end if;
  sanitized:=jsonb_build_array(jsonb_build_object('kind',m->>'kind','storage',m->>'storage') || case when m->>'kind'='video' then jsonb_build_object('duration',m->'duration') else '{}'::jsonb end);
 end loop;
 select * into old from public.strider_posts where id=p_id;
 if found then
  if old.user_id<>auth.uid() or old.post_type<>'social' or old.caption<>btrim(p_caption) or old.social_media<>sanitized then raise exception 'Conflicting publication';end if;return;
 end if;
 if (select count(*) from public.strider_posts where user_id=auth.uid() and post_type='social' and created_at>now()-interval '1 hour')>=20 then raise exception 'Publication limit reached';end if;
 insert into public.strider_posts(id,user_id,caption,visibility,post_type,social_media) values(p_id,auth.uid(),btrim(p_caption),'public','social',sanitized);
end $$;
